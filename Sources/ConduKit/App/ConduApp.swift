// The app: reads how it was started, opens the data folder, and owns the
// island, the menu bar icon and the Settings window.

import AppKit
import ConduCore

public final class ConduApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    public static let shared = ConduApp()

    public private(set) var options = LaunchOptions()
    public private(set) var store: ConfigStore!
    public private(set) var island: IslandController!
    public private(set) var settings: SettingsController!
    private var statusItem: NSStatusItem?
    private var control: ControlServer?

    /// Starts the app; returns when it quits.
    public static func main() {
        let options = LaunchOptions.parse(Array(CommandLine.arguments.dropFirst()))
        if options.showVersion {
            print("Condu \(conduVersion)")
            return
        }
        if options.showHelp || !options.unknown.isEmpty {
            for u in options.unknown { FileHandle.standardError.write(Data("unknown argument: \(u)\n".utf8)) }
            print(LaunchOptions.help)
            exit(options.unknown.isEmpty ? 0 : 2)
        }
        // The tests' socket never opens on the user's own data: what is sealed there opens with the real key.
        let dataDir = options.dataDir.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? FileGate.defaultDataDir()
        if options.e2eSocket != nil, FileGate.resolved(dataDir).path == FileGate.resolved(FileGate.defaultDataDir()).path {
            FileHandle.standardError.write(Data("--e2e needs --data-dir, with a folder other than the usual one\n".utf8))
            exit(2)
        }
        #if SHIP
        // The packaged app has no test mode at all (`scripts/package.sh` builds it so).
        if options.e2eSocket != nil {
            FileHandle.standardError.write(Data("this build has no --e2e\n".utf8))
            exit(2)
        }
        #endif
        shared.options = options
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = shared
        app.mainMenu = textMenu()
        app.run()
    }

    /// Never seen, as Condu has no menu bar of its own: but AppKit finds ⌘C, ⌘V and the like for a text field only in the
    /// app's menu.
    private static func textMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        for (title, action, key) in [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                     ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        let emoji = edit.addItem(withTitle: "Emoji & Symbols", action: #selector(NSApplication.orderFrontCharacterPalette(_:)), keyEquivalent: " ")
        emoji.keyEquivalentModifierMask = [.control, .command]
        let menu = NSMenu()
        menu.addItem(withTitle: edit.title, action: nil, keyEquivalent: "").submenu = edit
        return menu
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // One Condu per data folder: a second start of the normal one only opens Settings there.
        if options.dataDir == nil, options.e2eSocket == nil, let id = Bundle.main.bundleIdentifier {
            let notCounted = [ProcessInfo.processInfo.processIdentifier, options.replaces]
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            if running.contains(where: { !notCounted.contains($0.processIdentifier) }) {
                DistributedNotificationCenter.default().postNotificationName(
                    ConduApp.showSettings, object: nil, userInfo: nil, deliverImmediately: true)
                NSApp.terminate(nil)
                return
            }
        }

        let dataDir = options.dataDir.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? FileGate.defaultDataDir()
        guard FileGate.canHoldData(dataDir) else {
            FileHandle.standardError.write(Data("Condu doesn't keep its data in \(dataDir.path)\n".utf8))
            exit(2)
        }
        FileGate.open(dataDir: dataDir)
        try? FileGate.shared.makeDirectory(FileGate.shared.dataDir)
        try? FileGate.shared.makeDirectory(FileGate.shared.tempDir)

        store = ConfigStore(gate: .shared)
        I18nLoader.apply(store.config)
        PanelRegistry.registerAll()

        island = IslandController(store: store, services: AppServices.adapters(options, gate: store.gate))
        settings = SettingsController(store: store)
        settings.onAction = { [weak self] in self?.settingsAction($0) }
        settings.says = { [weak self] in $0 == "action.update" ? self.map { AppServices.updateWords($0.store.config.update.feed) } : nil }
        settings.brings = {
            guard let updater = AppServices.updater, case .out(let feed) = updater.state else { return [] }
            return feed.brings(I18n.shared.lang)
        }
        settings.onRecording = { [weak self] on in self.map { AppServices.holdHotkeys(on, $0) } }
        settings.freeKey = { [weak self] combo in self?.options.e2eSocket != nil || Hotkeys.shared.free(combo) }
        settings.resting = { [weak self] in self?.island.resting($0) ?? $0.idle }
        settings.wallpaper = { [weak self] in self?.island.wallpaperTheme }
        settings.pickFolder = { [weak self] done in
            self?.island.services.picker.chooseFolder { url in
                guard let self = self, let url = url else { return }
                if self.store.gate.canDeliver(to: url) { return done(url) }
                self.island.show(Popup(kind: .message, symbols: ["folder"], title: tr("That folder can't be written to"), body: url.path,
                                       canWait: true))
            }
        }
        island.openSettings = { [weak self] in self?.settings.show(page: $0) }
        let desk = PermissionDesk(island: island)
        settings.permission = { desk.state($0) }
        settings.onPermission = { [weak self] in desk.press($0) { self?.settings.lookAtPermissions() } }
        // Given in System Settings meanwhile: the popups heed it at once too.
        settings.onPermissionsChanged = { AppServices.permissionsChanged() }

        store.onChange = { [weak self] in
            guard let self = self else { return }
            self.island.configChanged()
            AppServices.configChanged(self)
            self.settings.refresh()
            self.syncStatusItem()
        }
        store.watch()
        if options.e2eSocket != nil { island.heedOnlyTests() }
        island.start()
        syncStatusItem()
        AppServices.start(self)

        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(openSettings), name: ConduApp.showSettings, object: nil,
            suspensionBehavior: .deliverImmediately)
        #if !SHIP
        if let socket = options.e2eSocket {
            control = ControlServer(path: socket, app: self)
            control?.start()
        }
        #endif
        if options.openSettings { settings.show() }
    }

    static let showSettings = NSNotification.Name("dev.condu.mac.showSettings")

    public func applicationWillTerminate(_ notification: Notification) {
        AppServices.stop()
        island?.shutdown()
        store?.stop()
        control?.stop()
    }

    /// Opening the app again while it runs (from Applications) is the way to
    /// Settings when the menu bar icon is switched off.
    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settings.show()
        return false
    }

    // MARK: The menu bar icon

    private func syncStatusItem() {
        let wanted = store.config.general.showMenuIcon
        if wanted, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let image = Painter.symbolImage(["capsule.tophalf.filled", "capsule.fill", "capsule"], size: 14, weight: .medium)
            image?.isTemplate = true
            item.button?.image = image
            item.button?.toolTip = "Condu"
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusItem = item
        } else if !wanted, let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, key: String = "", symbol: String? = nil) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            item.image = symbol.flatMap { Painter.symbolImage([$0], size: 13) }
            item.image?.isTemplate = true
            menu.addItem(item)
        }
        add(tr("Settings…"), #selector(openSettings), key: ",")
        add(tr("Keys and help"), #selector(openHelp))
        add(island.paused ? tr("Show the island again") : tr("Pause the island"), #selector(togglePause),
            symbol: island.paused ? "play.fill" : "pause.fill")
        menu.addItem(.separator())
        add(tr("Restart Condu"), #selector(restart))
        add(tr("Quit Condu"), #selector(quit), key: "q")
    }

    @objc public func openSettings() {
        settings.show()
    }

    @objc private func openHelp() {
        settings.show(page: "keys")
    }

    @objc private func togglePause() {
        island.setPaused(!island.paused)
    }

    @objc func restart() {
        let url = Bundle.main.bundleURL
        guard url.pathExtension == "app" else { return }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.createsNewApplicationInstance = true
        // The new one finds this one still running: it is told not to count it, or both would quit.
        cfg.arguments = ["--replaces", String(ProcessInfo.processInfo.processIdentifier)]
        if let dir = options.dataDir { cfg.arguments += ["--data-dir", dir] }
        #if !SHIP
        // The tests' Condu stays the tests': its socket, and the clipboard and the stand-in internet it was told of.
        if let socket = options.e2eSocket {
            cfg.arguments += ["--e2e", socket]
            cfg.environment = ProcessInfo.processInfo.environment.filter { $0.key.hasPrefix("CONDU_") }
        }
        #endif
        // It takes over the keys, the popups and the files: this one lets go of them first.
        AppServices.stop()
        island.shutdown()
        store.stop()
        NSWorkspace.shared.openApplication(at: url, configuration: cfg) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: Things Settings asks for

    private func settingsAction(_ key: String) {
        switch key {
        case "open-data": NSWorkspace.shared.activateFileViewerSelecting([store.url])
        case "open-config": NSWorkspace.shared.open(store.url)
        default: AppServices.settingsAction(key, self)
        }
    }
}

/// Pages of macOS' own Settings, opened by their address. Nothing is changed there for the user.
public enum SystemSettings {
    /// macOS 13 gave the pages of `SettingsPages` new addresses.
    static var modern: Bool {
        if #available(macOS 13, *) { return true }
        return false
    }

    public enum Page: String {
        case fullDiskAccess = "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        case accessibility = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case automation = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
        case screenRecording = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        case location = "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
        case bluetoothPrivacy = "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth"
        case bluetooth = "x-apple.systempreferences:com.apple.preferences.Bluetooth"
        case displays = "x-apple.systempreferences:com.apple.preference.displays"
        case sound = "x-apple.systempreferences:com.apple.preference.sound"
        case focus = "x-apple.systempreferences:com.apple.preference.notifications?focus"
        case battery = "x-apple.systempreferences:com.apple.preference.battery"
        /// (Asked for on macOS 14 and later only.)
        case wallpaper = "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension"
    }
}
