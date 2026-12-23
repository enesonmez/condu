// What runs for the whole app rather than for one tab: popups from the Mac
// (volume, Caps Lock…), the keys that work in every app, updates.

import AppKit
import ConduCore

public enum AppServices {
    /// The adapters to macOS and the internet the tabs get. The end-to-end
    /// tests' Condu never reaches the real internet or the real desktop:
    /// its requests go to the stub the test names (or nowhere), and its
    /// desktop is only remembered.
    static func adapters(_ options: LaunchOptions, gate: FileGate) -> Services {
        let services = Services()
        guard options.e2eSocket != nil else { return services }
        // ("live" is for the one check a person asks for by hand: the real services, asked by the real app.)
        let stub = ProcessInfo.processInfo.environment["CONDU_NET"] ?? ""
        services.slots["net"] = stub.isEmpty ? NoNet() as NetSource : (stub == "live" ? URLNet() : URLNet(stub: stub)) as NetSource
        services.slots["desktop"] = MemoryDesktop() as Desktop
        // Nor is anything of this Mac read: which app is in front, what runs, what Notification Centre holds.
        services.slots["usage"] = ScriptedUsage() as UsageSource
        services.slots["processes"] = ScriptedProcesses() as ProcessSource
        services.slots["notices"] = ScriptedNotices() as NoticeSource
        // And no player is asked or told anything.
        services.slots["music"] = ScriptedMusic() as MusicSource
        // No switch of this Mac is read or touched, and no key is taken.
        services.scriptControls()
        // Nor is the user's Keychain: the key is a file, and a test may have macOS "ask" for it.
        // No program is started, the screen isn't read and none of macOS' own windows opens.
        services.slots["runner"] = ScriptedRunner() as Runner
        services.slots["screen"] = ScriptedScreen(gate: gate) as ScreenSource
        services.slots["picker"] = ScriptedPicker() as FilePicker
        services.slots["seal"] = ScriptedSeal(gate: gate, locked: ProcessInfo.processInfo.environment["CONDU_SEAL"] == "locked") as Sealer
        return services
    }

    /// Called once the island is up.
    static func start(_ app: ConduApp) {
        syncHotkeys(app)
        let look: (Notification) -> Void = { [weak app] _ in
            if let app = app { syncWallpaperTheme(app) }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        observers = [
            NotificationCenter.default.addObserver(forName: WallpaperJobs.desktopChanged, object: nil, queue: .main, using: look),
            workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main, using: look),
            workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
                look($0)
                // macOS tells nobody that a permission was given or taken back: looked up now and then.
                popups?.again()
            },
        ]
        syncWallpaperTheme(app)
        popups = SystemPopups(services: app.island.services, gate: app.store.gate, paused: { [weak app] in app?.island.paused == true },
                              show: { [weak app] in app?.island.show($0) })
        popups?.follow(app.store.config.popups)
    }

    static func configChanged(_ app: ConduApp) {
        syncHotkeys(app)
        syncWallpaperTheme(app)
        popups?.follow(app.store.config.popups)
    }

    /// The popups that come from the Mac itself (volume, charger, Wi-Fi…).
    private(set) static var popups: SystemPopups?

    static func stop() {
        popups?.stop()
        popups = nil
        Hotkeys.shared.removeAll()
        for o in observers {
            NotificationCenter.default.removeObserver(o)
            NSWorkspace.shared.notificationCenter.removeObserver(o)
        }
        observers = []
    }

    private static var observers: [NSObjectProtocol] = []

    // MARK: Colours from the desktop's picture (`theme = "wallpaper"`)

    /// The picture looked at last: its place and when it was written.
    private static var seenPicture: String?

    /// Looks at the desktop's picture in the background, only while the
    /// theme asks for its colours, and only when it is another picture than
    /// last time. macOS doesn't tell when the user changes the picture, so
    /// this looks when Condu changes it, when the Space changes and when the
    /// Mac wakes.
    static func syncWallpaperTheme(_ island: IslandController) {
        guard island.config.theme == Theme.wallpaperName else {
            if seenPicture != nil {
                seenPicture = nil
                island.setWallpaperTheme(nil)
            }
            return
        }
        guard let path = island.services.desktop.slots().first(where: { !$0.path.isEmpty })?.path else { return }
        // Of a wallpaper that moves macOS doesn't say which it is: colours of another would be wrong.
        guard path != island.services.desktop.standIn else {
            seenPicture = path
            island.setWallpaperTheme(nil)
            return
        }
        let written = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
        let stamp = "\(path) \(written?.timeIntervalSince1970 ?? 0)"
        guard stamp != seenPicture else { return }
        seenPicture = stamp
        let work = island.services.work
        work.run { [weak island] in
            guard let pixels = PictureTools.pixels(URL(fileURLWithPath: path)) else { return }
            let theme = WallColours.theme(of: pixels)
            work.main {
                // An older picture that took longer to read is not the one that is up.
                if seenPicture == stamp { island?.setWallpaperTheme(theme) }
            }
        }
    }

    static func syncWallpaperTheme(_ app: ConduApp) { syncWallpaperTheme(app.island) }

    /// What the keys that work in every app do.
    static func hotkey(_ name: String, _ app: ConduApp) {
        switch name {
        case "search": app.island.toggle(.search)
        case "screenshot": (app.island.panel(.tools) as? ToolsPanel)?.shoot(.area)
        default: break
        }
    }

    private static var hotkeys: [String: String] = [:]
    /// Those of them that macOS didn't give: whatever held the key may have let go of it by the next time.
    private static var refused: Set<String> = []

    private static func syncHotkeys(_ app: ConduApp) {
        // The tests' Condu takes no key from the user's own apps.
        guard app.options.e2eSocket == nil else { return }
        syncHotkeys(app.store.config, show: app.island.show) { name, combo in
            Hotkeys.shared.set(name, combo) { [weak app] in
                guard let app = app else { return }
                hotkey(name, app)
            }
        }
    }

    /// `take` registers a key and says whether macOS gave it. (Internal, for the tests, which take none.)
    static func syncHotkeys(_ cfg: Config, show: (Popup) -> Void, take: (String, String) -> Bool) {
        let wanted = ["search": cfg.panelOrder.contains(.search) ? cfg.search.hotkey : "",
                      "screenshot": cfg.panelOrder.contains(.tools) ? cfg.screenshots.hotkey : ""]
        let changed = wanted.filter { hotkeys[$0.key] != $0.value }
        hotkeys = wanted
        // First the old ones go: the two keys may have changed places.
        for name in changed.keys { _ = take(name, "") }
        for (name, combo) in wanted where changed[name] != nil || refused.contains(name) {
            if take(name, combo) { refused.remove(name) } else { refused.insert(name) }
            // Said once, and kept until it can be seen: otherwise the key would just do nothing.
            if refused.contains(name), changed[name] != nil {
                let title = name == "screenshot" ? tr("The screenshot key doesn't work") : tr("The Search key doesn't work")
                show(Popup(kind: .message, symbols: ["keyboard"], title: title,
                           body: trf("{} is taken by another app, or is no key combination. Choose another in config.toml.",
                                     Hotkeys.shown(combo).isEmpty ? combo : Hotkeys.shown(combo)),
                           canWait: true, key: name == "search" ? "hotkey" : "hotkey." + name))
            }
        }
    }

    static func permissionsChanged() {
        popups?.again()
    }

    /// A button in Settings that the app itself doesn't know.
    static func settingsAction(_ key: String, _ app: ConduApp) {
        switch key {
        case "calendars":
            // The list of followed calendars is in the Calendar tab.
            guard app.store.config.panelOrder.contains(.calendar) else {
                app.island.show(Popup(kind: .message, symbols: ["calendar"], title: tr("The Calendar tab is switched off"),
                                      body: tr("Switch it on in Settings, Tabs."), canWait: true))
                return
            }
            app.island.expand(.calendar)
            (app.island.panel(.calendar) as? CalendarPanel)?.manage()
        default: break
        }
    }
}
