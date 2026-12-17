// What runs for the whole app rather than for one tab: popups from the Mac
// (volume, Caps Lock…), the keys that work in every app, updates.

import AppKit
import ConduCore

public enum AppServices {
    /// The adapters to macOS and the internet the tabs get. The end-to-end
    /// tests' Condu never reaches the real internet or the real desktop:
    /// its requests go to the stub the test names (or nowhere), and its
    /// desktop is only remembered.
    static func adapters(_ options: LaunchOptions) -> Services {
        let services = Services()
        guard options.e2eSocket != nil else { return services }
        // ("live" is for the one check a person asks for by hand: the real services, asked by the real app.)
        let stub = ProcessInfo.processInfo.environment["CONDU_NET"] ?? ""
        services.slots["net"] = stub.isEmpty ? NoNet() as NetSource : (stub == "live" ? URLNet() : URLNet(stub: stub)) as NetSource
        services.slots["desktop"] = MemoryDesktop() as Desktop
        return services
    }

    /// Called once the island is up.
    static func start(_ app: ConduApp) {
        syncHotkeys(app)
        let look: (Notification) -> Void = { [weak app] _ in
            guard let app = app else { return }
            syncWallpaperTheme(app)
        }
        observers = [
            NotificationCenter.default.addObserver(forName: WallpaperJobs.desktopChanged, object: nil, queue: .main, using: look),
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main,
                                                              using: look),
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: look),
        ]
        syncWallpaperTheme(app)
    }

    static func configChanged(_ app: ConduApp) {
        syncHotkeys(app)
        syncWallpaperTheme(app)
    }

    static func stop() {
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
    static func syncWallpaperTheme(_ app: ConduApp) {
        guard app.store.config.theme == Theme.wallpaperName else {
            if seenPicture != nil {
                seenPicture = nil
                app.island.setWallpaperTheme(nil)
            }
            return
        }
        guard let path = app.island.services.desktop.slots().first(where: { !$0.path.isEmpty })?.path else { return }
        let written = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
        let stamp = "\(path) \(written?.timeIntervalSince1970 ?? 0)"
        guard stamp != seenPicture else { return }
        seenPicture = stamp
        let work = app.island.services.work
        work.run { [weak app] in
            guard let pixels = PictureTools.pixels(URL(fileURLWithPath: path)) else { return }
            let theme = WallColours.theme(of: pixels)
            work.main { app?.island.setWallpaperTheme(theme) }
        }
    }

    /// What the keys that work in every app do.
    static func hotkey(_ name: String, _ app: ConduApp) {
        switch name {
        case "search": app.island.toggle(.search)
        default: break
        }
    }

    private static var hotkeys: [String: String] = [:]

    private static func syncHotkeys(_ app: ConduApp) {
        // The tests' Condu takes no key from the user's own apps.
        guard app.options.e2eSocket == nil else { return }
        let cfg = app.store.config
        let wanted = ["search": cfg.panelOrder.contains(.search) ? cfg.search.hotkey : ""]
        for (name, combo) in wanted where hotkeys[name] != combo {
            hotkeys[name] = combo
            let works = Hotkeys.shared.set(name, combo) { [weak app] in
                guard let app = app else { return }
                hotkey(name, app)
            }
            // Said once, and kept until it can be seen: otherwise the key would just do nothing.
            if !works {
                app.island.show(Popup(kind: .message, symbols: ["keyboard"], title: tr("The Search key doesn't work"),
                                      body: trf("{} is taken by another app, or is no key combination. Choose another in config.toml.",
                                                Hotkeys.shown(combo).isEmpty ? combo : Hotkeys.shown(combo)),
                                      canWait: true, key: "hotkey"))
            }
        }
    }

    /// A button in Settings that the app itself doesn't know.
    static func settingsAction(_ key: String, _ app: ConduApp) {
        switch key {
        case "calendars":
            // The list of followed calendars is in the Calendar tab.
            guard app.store.config.panelOrder.contains(.calendar) else { return }
            app.island.expand(.calendar)
            (app.island.panel(.calendar) as? CalendarPanel)?.manage()
        default: break
        }
    }

    /// Commands of the end-to-end tests for what is started here.
    static func e2e(_ args: [String: Any], _ app: ConduApp) -> [String: Any] {
        if let name = args["hotkey"] as? String {
            hotkey(name, app)
            app.island.finishAnimation()
            return ["keyboard": app.island.canvas.hasKeyboard]
        }
        if let key = args["settingsAction"] as? String {
            settingsAction(key, app)
            app.island.finishAnimation()
            return ["ok": true, "open": app.island.isOpen, "tab": app.island.active.rawValue]
        }
        // The remembered desktop: what it shows, and what was put on it.
        if let desk = app.island.services.desktop as? MemoryDesktop, args["desktop"] != nil {
            if let path = args["desktop"] as? String {
                desk.shown = desk.shown.map { DeskSlot(screen: $0.screen, path: path) }
                syncWallpaperTheme(app)
            }
            if let refuses = args["refuses"] as? Bool { desk.refuses = refuses }
            if let lag = args["lag"] as? Int { desk.lag = lag }
            return ["ok": true, "shown": desk.shown.map { $0.path }, "sets": desk.sets]
        }
        return ["ok": false, "error": "no such service"]
    }
}
