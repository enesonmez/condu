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
        #if !SHIP
        guard options.e2eSocket != nil else { return services }
        // ("live" is for the one check a person asks for by hand: the real services, asked by the real app.)
        let stub = ProcessInfo.processInfo.environment["CONDU_NET"] ?? ""
        services.slots["net"] = stub.isEmpty ? NoNet() as NetSource : (stub == "live" ? URLNet() : URLNet(stub: stub)) as NetSource
        services.slots["desktop"] = MemoryDesktop() as Desktop
        // Nor is anything of this Mac read: which app is in front, what runs, what Notification Centre holds.
        // (But where Condu itself is measured, scripts/measure.sh: made-up apps cost nothing to look at.)
        let looks = ProcessInfo.processInfo.environment["CONDU_LOOKS"] == "mac"
        if !looks {
            services.slots["usage"] = ScriptedUsage() as UsageSource
            services.slots["processes"] = ScriptedProcesses() as ProcessSource
        }
        services.slots["notices"] = ScriptedNotices() as NoticeSource
        // And no player is asked or told anything.
        services.slots["music"] = ScriptedMusic() as MusicSource
        // No switch of this Mac is read or touched, and no key is taken.
        if !looks { services.scriptControls() }
        // Nor is the user's Keychain: the key is a file, and a test may have macOS "ask" for it.
        // No program is started, the screen isn't read and none of macOS' own windows opens.
        let runner = ScriptedRunner()
        runner.tools.insert(.ditto)
        runner.real = [.ditto]
        services.slots["runner"] = runner as Runner
        services.slots["screen"] = ScriptedScreen(gate: gate) as ScreenSource
        services.slots["picker"] = ScriptedPicker() as FilePicker
        services.slots["seal"] = ScriptedSeal(gate: gate, locked: ProcessInfo.processInfo.environment["CONDU_SEAL"] == "locked") as Sealer
        #endif
        return services
    }

    /// Called once the island is up.
    static func start(_ app: ConduApp) {
        syncHotkeys(app)
        syncLogin(app)
        // (Not the tests' Condu: it isn't what starts with the user's Mac.)
        if app.options.e2eSocket == nil, app.store.config.general.startAtLogin { app.island.services.work.run { LoginItem.renew() } }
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
        var key = Updater.key
        #if !SHIP
        // The tests sign their made-up updates with a key of their own.
        if app.options.e2eSocket != nil, let theirs = ProcessInfo.processInfo.environment["CONDU_UPDATE_KEY"] { key = theirs }
        #endif
        updater = Updater(services: app.island.services, gate: app.store.gate, key: key)
        updater?.changed = { [weak app] in if let app = app { updateChanged(app) } }
        syncUpdates(app)
        // Those before 0.3.0 noted no version: one that was used has a tab it was left on, or has just started this one.
        let before = app.island.noteVersion()
        let used = !before.tab.isEmpty || app.options.replaces != nil
        if News.due(last: before.version, used: used) { app.island.show(news) }
        app.island.updatePage = { [weak app] in
            guard let app = app, let updater = updater, let feed = updater.found else { return nil }
            return UpdatePage(host: app.island, updater: updater, feed: feed) { [weak app] in
                updateAsked = true
                updater.install { app?.restart() }
            }
        }
        // Nobody has run Condu here before, or the tabs still wait to be chosen.
        if before.choosing == true || (before.version == nil && !used) { app.island.greet() }
    }

    static func configChanged(_ app: ConduApp) {
        syncHotkeys(app)
        syncLogin(app)
        syncWallpaperTheme(app)
        popups?.configChanged(app.store.config.popups)
        syncUpdates(app)
    }

    /// The popups that come from the Mac itself (volume, charger, Wi-Fi…).
    private(set) static var popups: SystemPopups?

    static func stop() {
        popups?.stop()
        popups = nil
        updateTimer?.invalidate()
        updateTimer = nil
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

    /// While a new key is waited for in Settings the old ones are let go: pressed, they are to arrive there.
    static func holdHotkeys(_ hold: Bool, _ app: ConduApp) {
        guard app.options.e2eSocket == nil else { return }
        if hold {
            Hotkeys.shared.removeAll()
            hotkeys = [:]
        } else {
            syncHotkeys(app)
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
                           body: trf("{} can't be used. Pick another in Settings.",
                                     Hotkeys.shown(combo).isEmpty ? combo : Hotkeys.shown(combo)),
                           canWait: true, key: name == "search" ? "hotkey" : "hotkey." + name))
            }
        }
    }

    // MARK: Starting at login

    /// What the file said last. At the start it is not told: the user may have switched Condu off in System Settings meanwhile.
    static var login: Bool?

    /// What the tests' Condu would have told macOS: it isn't added to what starts with the user's Mac.
    private(set) static var loginUntold: [Bool] = []

    private static func syncLogin(_ app: ConduApp) {
        let forTests = app.options.e2eSocket != nil
        let tell: (Bool) -> Bool = { on in
            guard forTests else { return LoginItem.set(on) }
            loginUntold.append(on)
            return true
        }
        syncLogin(app.store.config.general.startAtLogin, tell: tell) {
            app.store.set(table: "general", key: "start_at_login", value: ConfigEdit.literal($0))
        }
    }

    /// Tells macOS when it is another one than last time; `putBack` when macOS says no. (Internal, for the tests, which tell it nothing.)
    static func syncLogin(_ wanted: Bool, tell: (Bool) -> Bool, putBack: (Bool) -> Void) {
        let before = login ?? wanted
        login = wanted
        guard wanted != before, !tell(wanted) else { return }
        login = before
        putBack(before)
    }

    static func permissionsChanged() {
        popups?.again()
    }

    // MARK: Updates

    /// Said once after an update: where to read what is new.
    static var news: Popup {
        Popup(kind: .message, symbols: ["sparkles"], title: trf("Condu {} is installed", conduVersion), body: tr("Click to see what's new"),
              action: Action("settings", "about"), canWait: true, key: "news")
    }

    private(set) static var updater: Updater?
    private static var updateTimer: Timer?
    /// The user pressed "Look now": then what was found is said also when it is nothing.
    private static var updateAsked = false

    /// Looks once a day, and a minute after the start, while the user asked for it and there is an address and a key.
    private static func syncUpdates(_ app: ConduApp) {
        let wanted = app.store.config.general.updates && updater?.canLook(app.store.config.update.feed) == true
        if wanted, updateTimer == nil {
            // (Asked again at that moment: it may have been switched off since.)
            let look: (Timer) -> Void = { [weak app] _ in
                if let app = app, app.store.config.general.updates { updater?.look(at: app.store.config.update.feed) }
            }
            updateTimer = Timer.main(24 * 3600, repeats: true, tolerance: 3600, look)
            _ = Timer.main(60, repeats: false, tolerance: 30, look)
        } else if !wanted {
            updateTimer?.invalidate()
            updateTimer = nil
        }
    }

    /// What the update's row in Settings says, and its button.
    static func updateWords(_ feed: String) -> (detail: String, button: String) {
        guard let updater = updater, updater.canLook(feed) else { return (tr("Only once an address for updates is set."), tr("Look now")) }
        switch updater.state {
        case .unknown: return ("", tr("Look now"))
        case .looking: return (tr("Looking…"), tr("Look now"))
        case .newest: return (tr("This is the newest"), tr("Look now"))
        case .out(let f): return (trf("Condu {} is out", f.version), tr("Install and restart"))
        case .installing: return (tr("Installing…"), tr("Install and restart"))
        case .failed(let why): return (updateTrouble(why), tr("Look now"))
        }
    }

    static func updateTrouble(_ why: Updater.Why) -> String {
        switch why {
        case .noAnswer: return tr("The update address didn't answer.")
        case .notOurs: return tr("Not signed by Condu's makers: nothing was changed.")
        case .cantReplace: return tr("Move Condu to a folder of your own first.")
        case .notPut: return tr("The update couldn't be put in place. Nothing has changed.")
        }
    }

    /// The updater found or did something: Settings shows it, and the island says what the user has to know.
    private static func updateChanged(_ app: ConduApp) {
        app.settings.refresh()
        guard let state = updater?.state else { return }
        // Its page is open: that says all of it.
        if app.island.page is UpdatePage { return app.island.redraw() }
        let asked = updateAsked
        var say: (title: String, body: String)?, leads: Action?
        switch state {
        case .out(let f):
            // Found anew every day: told once, unless the user asked.
            if asked || app.island.told != f.version { (say, leads) = ((trf("Condu {} is out", f.version), tr("Click to see what it brings")), Action("update")) }
            app.island.tell(of: f.version)
        case .newest: if asked { say = (tr("Updates"), tr("This is the newest")) }
        // (One that nobody asked for fails in silence: a Mac that is offline says so often enough.)
        case .failed(let why): if asked { say = (tr("Updates"), updateTrouble(why)) }
        case .unknown, .looking, .installing: return
        }
        updateAsked = false
        if let say = say {
            app.island.show(Popup(kind: .message, symbols: ["arrow.down.circle"], title: say.title, body: say.body, action: leads, canWait: true, key: "update"))
        }
    }

    static let changes = URL(string: "https://github.com/enesonmez/condu/releases")

    /// A button in Settings that the app itself doesn't know.
    static func settingsAction(_ key: String, _ app: ConduApp) {
        switch key {
        case "update":
            guard let updater = updater, updater.canLook(app.store.config.update.feed) else {
                app.island.show(Popup(kind: .message, symbols: ["arrow.down.circle"], title: tr("Updates"),
                                      body: tr("Only once an address for updates is set."), canWait: true, key: "update"))
                return
            }
            updateAsked = true
            if case .out = updater.state { updater.install { [weak app] in app?.restart() } } else {
                updater.look(at: app.store.config.update.feed)
            }
        case "changes": changes.map(app.island.open)
        case "guide": URL(string: "https://github.com/enesonmez/condu/blob/main/docs/GUIDE.md").map(app.island.open)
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
