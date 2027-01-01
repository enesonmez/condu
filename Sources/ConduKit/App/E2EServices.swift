// What the end-to-end tests say to the stand-ins behind the app's adapters:
// what to answer, and to tell what was asked of them. It is the `service`
// command of ControlServer; which stand-ins there are is in `AppServices.adapters`.

import AppKit
import ConduCore

extension AppServices {
    /// Commands of the end-to-end tests for what is started here.
    static func e2e(_ args: [String: Any], _ app: ConduApp) -> [String: Any] {
        if let name = args["hotkey"] as? String {
            hotkey(name, app)
            app.island.finishAnimation()
            return ["keyboard": app.island.canvas.hasKeyboard]
        }
        if args["looksByItself"] != nil {
            // As once a day.
            updater?.look(at: app.store.config.update.feed)
            return ["ok": true]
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
            return ["ok": true, "quits": source.quits, "forced": source.forced, "looks": source.looks]
        }
        if let told = args["notices"] as? [String: Any], let source = app.island.services.notices as? ScriptedNotices {
            switch told["problem"] as? String {
            case "needsAccess"?: source.answer = .failure(.needsAccess)
            case "unreadable"?: source.answer = .failure(.unreadable)
            default:
                if let list = told["list"] as? [[String: Any]] {
                    source.answer = .success(list.enumerated().map { i, n in
                        Notice(id: n["id"] as? Int ?? i + 1, appID: "com.example.\((n["app"] as? String ?? "app").lowercased())", app: n["app"] as? String ?? "App",
                               title: n["title"] as? String ?? "", body: n["body"] as? String ?? "",
                               at: n["at"] as? Double ?? Now.date.timeIntervalSince1970 - Double(i))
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
                track.artAddress = t["artAddress"] as? String ?? ""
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
            // A second screen is connected and shows this.
            if let path = args["connect"] as? String {
                desk.shown.append(DeskSlot(screen: "2", path: path))
                NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
            }
            if let refuses = args["refuses"] as? Bool { desk.refuses = refuses }
            if let lag = args["lag"] as? Int { desk.lag = lag }
            if let on = args["fullscreen"] as? Bool { desk.fullscreen = on }
            return ["ok": true, "shown": desk.shown.map { $0.path }, "sets": desk.sets]
        }
        return ["ok": false, "error": "no such service"]
    }
}
