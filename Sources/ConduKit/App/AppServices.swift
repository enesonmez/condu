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
        observers = [
            NotificationCenter.default.addObserver(forName: WallpaperJobs.desktopChanged, object: nil, queue: .main, using: look),
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main,
                                                              using: look),
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: look),
            // macOS tells nobody that a permission was given or taken back: looked up now and then, not at every Space.
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
                popups?.again()
            },
        ]
        syncWallpaperTheme(app)
        popups = SystemPopups(services: app.island.services, gate: app.store.gate) { [weak app] in app?.island.show($0) }
        popups?.follow(app.store.config.popups)
    }

    static func configChanged(_ app: ConduApp) {
        syncHotkeys(app)
        syncWallpaperTheme(app)
        popups?.follow(app.store.config.popups)
    }

    /// The popups that come from the Mac itself (volume, charger, Wi-Fi…).
    private static var popups: SystemPopups?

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
        case "screenshot": (app.island.panel(.tools) as? ToolsPanel)?.shoot(.area)
        default: break
        }
    }

    private static var hotkeys: [String: String] = [:]

    private static func syncHotkeys(_ app: ConduApp) {
        // The tests' Condu takes no key from the user's own apps.
        guard app.options.e2eSocket == nil else { return }
        let cfg = app.store.config
        let wanted = ["search": cfg.panelOrder.contains(.search) ? cfg.search.hotkey : "",
                      "screenshot": cfg.panelOrder.contains(.tools) ? cfg.screenshots.hotkey : ""]
        for (name, combo) in wanted where hotkeys[name] != combo {
            hotkeys[name] = combo
            let works = Hotkeys.shared.set(name, combo) { [weak app] in
                guard let app = app else { return }
                hotkey(name, app)
            }
            // Said once, and kept until it can be seen: otherwise the key would just do nothing.
            if !works {
                let title = name == "screenshot" ? tr("The screenshot key doesn't work") : tr("The Search key doesn't work")
                app.island.show(Popup(kind: .message, symbols: ["keyboard"], title: title,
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
        if let told = args["usage"] as? [String: Any], let usage = app.island.services.usage as? ScriptedUsage {
            if let name = told["front"] as? String { usage.app = name.isEmpty ? nil : FrontApp(name: name, path: "/Applications/\(name).app") }
            if let names = told["running"] as? [String] { usage.apps = names }
            if let idle = told["idleMs"] as? Int { usage.idleMs = idle }
            switch told["say"] as? String {
            case "front"?: usage.say(.front)
            case "away"?: usage.say(.away)
            case "back"?: usage.say(.back)
            default: break
            }
            return ["ok": true, "watched": usage.watched]
        }
        if let told = args["processes"] as? [String: Any], let source = app.island.services.processes as? ScriptedProcesses {
            if let list = told["apps"] as? [[String: Any]] {
                // Each look a second later, every app having used its share of a processor meanwhile.
                source.samples = (1...600).map { n in
                    var s = SystemSample()
                    s.atNs = UInt64(n) * 1_000_000_000
                    s.cpus = 4
                    s.cpuBusy = UInt64(n) * 25
                    s.cpuAll = UInt64(n) * 100
                    s.memoryAll = 8 << 30
                    s.memoryUsed = 5 << 30
                    s.diskBytes = UInt64(n) * 1_000_000
                    s.netBytes = UInt64(n) * 200_000
                    s.procs = list.enumerated().map { i, a in
                        ProcSample(pid: 100 + i, started: 1, path: a["path"] as? String ?? "", cpuNs: UInt64(n) * UInt64(a["cpuMs"] as? Int ?? 0) * 1_000_000,
                                   memory: UInt64(a["memoryMB"] as? Int ?? 0) << 20)
                    }
                    return s
                }
            }
            if let endable = told["endable"] as? [String] { source.endable = Set(endable) }
            if let stubborn = told["stubborn"] as? [String] { source.stubborn = Set(stubborn) }
            return ["ok": true, "quits": source.quits, "forced": source.forced]
        }
        if let told = args["notices"] as? [String: Any], let source = app.island.services.notices as? ScriptedNotices {
            switch told["problem"] as? String {
            case "needsAccess"?: source.answer = .failure(.needsAccess)
            case "unreadable"?: source.answer = .failure(.unreadable)
            default:
                if let list = told["list"] as? [[String: Any]] {
                    source.answer = .success(list.enumerated().map { i, n in
                        Notice(id: n["id"] as? Int ?? i + 1, appID: "com.example.\((n["app"] as? String ?? "app").lowercased())", app: n["app"] as? String ?? "App",
                               title: n["title"] as? String ?? "", body: n["body"] as? String ?? "", at: Now.date.timeIntervalSince1970 - Double(i))
                    })
                }
            }
            if told["say"] as? Bool == true { source.say() }
            return ["ok": true, "reads": source.reads, "watched": source.watched]
        }
        if let told = args["controls"] as? [String: Any], let mac = app.island.services.slots["scripted.controls"] as? ScriptedControls {
            if let v = told["volume"] as? Double { mac.level = v }
            if let v = told["muted"] as? Bool { mac.isMuted = v }
            if let v = told["micMuted"] as? Bool { mac.mic = v }
            if let v = told["trusted"] as? Bool { mac.isTrusted = v }
            if told["losesTrust"] as? Bool == true { mac.loseTrust() }
            if let v = told["wifiName"] as? String { mac.wifiName = v.isEmpty ? nil : v }
            if let v = told["wifiOn"] as? Bool { mac.wifiOn = v }
            if let v = told["names"] as? Bool { mac.names = v }
            if let v = told["namesRefused"] as? Bool { mac.namesRefused = v }
            if let v = (told["bluetoothPermission"] as? String).flatMap(Permission.init(rawValue:)) { mac.bluetoothPermission = v }
            if let v = told["refusesDark"] as? Bool { mac.refusesDark = v }
            if let v = (told["darkPermission"] as? String).flatMap(Permission.init(rawValue:)) { mac.darkPermission = v }
            if let list = told["networks"] as? [[String: Any]] {
                mac.found = list.map { WifiNetwork(name: $0["name"] as? String ?? "", signal: $0["signal"] as? Int ?? -60, secured: $0["secured"] as? Bool ?? true) }
            }
            if let list = told["devices"] as? [[String: Any]] {
                mac.paired = list.map { BluetoothDevice(id: $0["id"] as? String ?? "", name: $0["name"] as? String ?? "", connected: $0["connected"] as? Bool ?? false) }
            }
            if let list = told["outputs"] as? [String] {
                mac.devices_ = list.enumerated().map { AudioDevice(id: UInt32($0.offset + 1), name: $0.element, isDefault: $0.offset == 0) }
            }
            if let b = told["battery"] as? [String: Any] {
                mac.power = Battery(percent: b["percent"] as? Int ?? 50, charging: b["pluggedIn"] as? Bool ?? false, pluggedIn: b["pluggedIn"] as? Bool ?? false)
            }
            var took: Bool?
            switch told["say"] as? String {
            case "volume"?: mac.say(.volume)
            case "mic"?: mac.say(.mic)
            case "wifi"?: mac.sayWifi()
            case "bluetooth"?: mac.sayBluetooth()
            case "wireless"?: mac.sayWireless()
            case "power"?: mac.sayPower()
            case "key up"?: took = mac.press(.volumeUp(fine: false))
            case "key down"?: took = mac.press(.volumeDown(fine: false))
            case "key mute"?: took = mac.press(.mute)
            case "caps on"?: took = mac.press(.capsLock(true))
            default: break
            }
            if told["follow"] as? Bool == true { popups?.follow(app.store.config.popups) }
            app.island.finishAnimation()
            var out: [String: Any] = ["ok": true, "did": mac.did, "listening": popups?.listening ?? [], "keys": mac.listensToKeys, "takesKeys": mac.takesKeys,
                                      "bluetoothQuestions": mac.bluetoothQuestions]
            if let t = took { out["took"] = t }
            if let p = app.island.popup { out["popup"] = ["title": p.title, "body": p.body] }
            return out
        }
        // The key to what is sealed: what the user answers macOS, and how often it asked.
        if let told = args["seal"] as? [String: Any], let seal = app.island.services.slots["seal"] as? ScriptedSeal {
            if let locked = told["locked"] as? Bool { seal.locked = locked }
            if let answer = told["answer"] as? Bool { seal.answer = answer }
            return ["ok": true, "asked": seal.asked, "locked": seal.locked]
        }
        if let told = args["music"] as? [String: Any], let source = app.island.services.music as? ScriptedMusic {
            if let yes = told["reply"] as? Bool { source.reply = yes ? .allowed : .refused }
            if let names = told["running"] as? [String] { source.players = Set(names.compactMap(MusicPlayer.init(rawValue:))) }
            for player in MusicPlayer.allCases {
                if (told["unasked"] as? [String])?.contains(player.rawValue) == true { source.permissions[player] = .unasked }
                if (told["notAllowed"] as? [String])?.contains(player.rawValue) == true { source.answers[player] = .notAllowed }
                if (told["noAnswer"] as? [String])?.contains(player.rawValue) == true { source.answers[player] = .noAnswer }
                guard let t = told[player.rawValue] as? [String: Any] else { continue }
                var track = Track(player: player)
                track.title = t["title"] as? String ?? ""
                track.artist = t["artist"] as? String ?? ""
                track.album = t["album"] as? String ?? ""
                track.durationMs = t["durationMs"] as? Int ?? 0
                track.positionMs = t["positionMs"] as? Int ?? 0
                track.playing = t["playing"] as? Bool ?? true
                track.volume = t["volume"] as? Int
                source.answers[player] = .track(track)
            }
            if let say = told["say"] as? [String: Any], let player = (say["player"] as? String).flatMap(MusicPlayer.init(rawValue:)) {
                var info = say
                info["player"] = nil
                source.say(player, info)
                app.island.finishAnimation()
            }
            return ["ok": true, "sent": source.sent, "asked": source.asked.map { $0.rawValue }, "watched": source.watched,
                    "requested": source.requested.map { $0.rawValue }, "surprises": source.surprises]
        }
        // The screen of the Tools tab: where the permission stands, what macOS "answers" when asked, how a picture goes.
        if let told = args["screen"] as? [String: Any], let screen = app.island.services.screen as? ScriptedScreen {
            if let v = (told["permissionNow"] as? String).flatMap(Permission.init(rawValue:)) { screen.permissionNow = v }
            if let v = (told["answer"] as? String).flatMap(Permission.init(rawValue:)) { screen.answer = v }
            if let v = (told["result"] as? String).flatMap(ShotResult.init(rawValue:)) { screen.result = v }
            return ["ok": true, "questions": screen.questions, "captures": screen.captures]
        }
        // What macOS' file window "picks" next.
        if let told = args["picker"] as? [String: Any], let picker = app.island.services.picker as? ScriptedPicker {
            if let paths = told["files"] as? [String] { picker.files = paths.map { URL(fileURLWithPath: $0) } }
            if let path = told["folder"] as? String { picker.folder = path.isEmpty ? nil : URL(fileURLWithPath: path) }
            return ["ok": true, "asked": picker.asked]
        }
        // Which programs were asked for: none may ever be started by the tests' Condu.
        if args["runner"] != nil, let runner = app.island.services.runner as? ScriptedRunner {
            return ["ok": true, "ran": runner.ran.map { $0.tool.rawValue }]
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
