// The door the end-to-end tests drive the app through: a socket in the test's
// own folder that takes one command per line and answers each with one line
// of JSON. It exists only when the app is started with `--e2e <socket>`, and
// only the user who started the app can open it.
//
// A command does what the pointer or the keyboard would do, through the same
// code: a click is looked up among the regions the tab drew, text goes into
// the real field. So what passes here works by hand too.

import AppKit
import ConduCore
import IOSurface

final class ControlServer {
    private let path: String
    private unowned let app: ConduApp
    private var listener: DispatchSourceRead?
    private var clients: [Int32: (source: DispatchSourceRead, buffer: Data)] = [:]

    init(path: String, app: ConduApp) {
        self.path = path
        self.app = app
    }

    /// What the app would have opened (links, files, apps) since the last `opened`.
    private var opened: [String] = []

    func start() {
        app.island.openHook = { [weak self] what in self?.opened.append(what) }
        // Tests make no noise: a sound is only written down.
        app.island.services.chime.play = { [weak self] name in self?.opened.append("sound " + name) }
        let url = URL(fileURLWithPath: path)
        // The socket is a file: it goes where Condu may write, or nowhere.
        guard FileGate.shared.allows(url) else {
            Log.debug("e2e: \(path) is not a place for the socket")
            return
        }
        unlink(path) // allowed: the test socket this very server made, in the data folder
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: addr.sun_path) else {
            Log.debug("e2e: the socket's path is too long")
            close(fd)
            return
        }
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            for (i, b) in bytes.enumerated() { raw[i] = b }
        }
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        // For this user alone (0600) from its first moment, not only once it stands there.
        let usual = umask(0o177)
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, size) } }
        umask(usual)
        guard bound == 0, listen(fd, 4) == 0 else {
            close(fd)
            return
        }
        let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        src.setEventHandler { [weak self] in self?.accept(fd) }
        src.setCancelHandler { close(fd) }
        src.resume()
        listener = src
    }

    func stop() {
        listener?.cancel()
        listener = nil
        for (_, c) in clients { c.source.cancel() }
        clients.removeAll()
        unlink(path) // allowed: the test socket this very server made, in the data folder
    }

    private func accept(_ fd: Int32) {
        let client = Darwin.accept(fd, nil, nil)
        guard client >= 0 else { return }
        var on: Int32 = 1
        setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        let src = DispatchSource.makeReadSource(fileDescriptor: client, queue: .main)
        src.setEventHandler { [weak self] in self?.read(client) }
        src.setCancelHandler { close(client) }
        clients[client] = (src, Data())
        src.resume()
    }

    private func read(_ fd: Int32) {
        var chunk = [UInt8](repeating: 0, count: 65536)
        let n = Darwin.read(fd, &chunk, chunk.count)
        guard n > 0, var client = clients[fd] else {
            clients[fd]?.source.cancel()
            clients[fd] = nil
            return
        }
        client.buffer.append(contentsOf: chunk[0..<n])
        while let nl = client.buffer.firstIndex(of: 0x0A) {
            let line = client.buffer.subdata(in: client.buffer.startIndex..<nl)
            client.buffer.removeSubrange(client.buffer.startIndex...nl)
            clients[fd] = client
            let reply = answer(line)
            var out = (try? JSONSerialization.data(withJSONObject: reply, options: [.sortedKeys])) ?? Data("{}".utf8)
            out.append(0x0A)
            out.withUnsafeBytes { _ = Darwin.write(fd, $0.baseAddress, out.count) }
            client = clients[fd] ?? client
        }
        clients[fd] = client
    }

    private func answer(_ line: Data) -> [String: Any] {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any], let cmd = object["cmd"] as? String else {
            return ["ok": false, "error": "expected a line of JSON with a cmd"]
        }
        var result = handle(cmd, object)
        if result["ok"] == nil { result["ok"] = true }
        return result
    }

    private func fail(_ message: String) -> [String: Any] {
        ["ok": false, "error": message]
    }

    private func handle(_ cmd: String, _ a: [String: Any]) -> [String: Any] {
        let island = app.island!
        switch cmd {
        case "ping":
            return ["version": conduVersion]
        case "state":
            return state()
        case "hover":
            let inside = a["inside"] as? Bool ?? true
            island.e2ePointer = inside
            island.pointer(inside: inside)
            return [:]
        case "finish":
            island.finishAnimation()
            return state()
        case "open":
            let tab = (a["tab"] as? String).flatMap(PanelID.init(rawValue:))
            if a["tab"] != nil, tab == nil { return fail("no such tab") }
            if let tab = tab, !island.config.panelOrder.contains(tab) { return fail("that tab is switched off") }
            island.expand(tab)
            island.finishAnimation()
            return state()
        case "close":
            island.e2ePointer = false
            island.pointer(inside: false)
            island.collapse()
            island.finishAnimation()
            return state()
        case "click", "press":
            island.canvas.display()
            guard let name = a["action"] as? String else { return fail("which action?") }
            let action = Action(parsing: name)
            guard let region = island.canvas.hits.region(for: action)
                ?? (action.arg.isEmpty ? island.canvas.hits.region(id: action.id) : nil) else {
                return fail("nothing to click called \(name); there is: \(hitNames().joined(separator: " "))")
            }
            let fx = a["fraction"] as? Double ?? 0.5
            let x = region.rect.x + region.rect.w * fx, y = region.rect.midY
            let phases: [Press.Phase] = cmd == "click" ? [.down, .up] : [.down, .drag, .up]
            for phase in phases {
                island.pressed(Press(action: region.action, phase: phase, x: x, y: y, rect: region.rect))
            }
            island.finishAnimation()
            island.canvas.display()
            return state()
        case "type":
            guard let field = a["field"] as? String, let text = a["text"] as? String else { return fail("which field, what text?") }
            island.canvas.display()
            // Fields are put in place after a draw: give that its turn.
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            guard island.canvas.type(field, text, commit: a["commit"] as? Bool ?? false) else {
                return fail("no field called \(field); there is: \(island.canvas.fieldIDs.joined(separator: " "))")
            }
            island.canvas.display()
            return state()
        case "keyboard":
            // A key as the keyboard sends it, through the app: shortcuts are found by the menu nobody sees.
            guard let c = a["char"] as? String, let code = a["code"] as? Int,
                  let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: a["command"] as? Bool == true ? .command : [],
                                           timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: island.window.windowNumber, context: nil,
                                           characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: UInt16(code))
            else { return fail("which key?") }
            NSApp.sendEvent(e)
            return state()
        case "key":
            let keys: [String: Key] = ["up": .up, "down": .down, "left": .left, "right": .right, "tab": .tab, "escape": .escape,
                                       "enter": .enter(command: false), "cmd+enter": .enter(command: true)]
            guard let key = (a["key"] as? String).flatMap({ keys[$0] }) else { return fail("which key?") }
            let used = island.key(key)
            island.finishAnimation()
            island.canvas.display()
            var s = state()
            s["used"] = used
            return s
        case "scroll":
            let c = island.layout.content
            island.scrolled(dy: a["dy"] as? Double ?? -40, x: a["x"] as? Double ?? c.midX, y: a["y"] as? Double ?? c.midY)
            return [:]
        case "drop":
            guard let paths = a["paths"] as? [String] else { return fail("which files?") }
            let urls = paths.map { URL(fileURLWithPath: $0) }
            guard island.dragEntered(urls) else { return fail("no tab takes these files") }
            island.finishAnimation()
            island.canvas.display()
            island.dropped(urls)
            island.canvas.display()
            return state()
        case "shot":
            guard let path = a["path"] as? String else { return fail("where to?") }
            island.finishAnimation()
            guard let image = island.snapshot(), let png = Painter.png(image) else { return fail("nothing to draw") }
            do { try FileGate.shared.write(png, to: URL(fileURLWithPath: path)) } catch { return fail("\(error)") }
            return ["width": image.width, "height": image.height]
        case "popup":
            let kind: Popup.Kind
            switch a["kind"] as? String ?? "message" {
            case "level": kind = .level(a["value"] as? Double ?? 0.5)
            case "word": kind = .word
            default: kind = .message
            }
            island.show(Popup(kind: kind, symbols: [a["symbol"] as? String ?? "bell"], title: a["title"] as? String ?? "Test",
                              body: a["body"] as? String ?? "", canWait: a["wait"] as? Bool ?? false))
            island.finishAnimation()
            return state()
        case "clock":
            Now.offset += a["advance"] as? Double ?? 0
            NotificationCenter.default.post(name: ControlServer.clockMoved, object: nil)
            island.timeJumped()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            island.finishAnimation()
            return state()
        case "fullscreen":
            island.fullscreenOverride = a["on"] as? Bool
            island.lookAround(animated: true)
            island.finishAnimation()
            return state()
        case "menubar":
            // As if the menu bar showed menus and icons there: [x, y, w, h] on the island's screen, from its top left.
            island.takenOverride = (a["taken"] as? [[Double]] ?? []).compactMap { $0.count == 4 ? Rect(x: $0[0], y: $0[1], w: $0[2], h: $0[3]) : nil }
            island.seesIcons = a["sees"] as? Bool ?? true
            if a["told"] as? Bool == true {
                // Nothing but macOS saying that something in the menu bar moved.
                NotificationCenter.default.post(name: Screens.menuBarMoved, object: nil)
                return state()
            }
            island.lookAround(animated: true)
            island.finishAnimation()
            return state()
        case "lock":
            island.lockedOverride = a["on"] as? Bool ?? true
            // As when macOS says that another app came to the front.
            island.environmentChanged()
            return [:]
        case "displays":
            island.displays(asleep: a["on"] as? Bool == false)
            return state()
        case "emoji":
            // As if macOS' window for emoji were open, or not (any more).
            island.emojiOverride = .some(a["on"] as? Bool == true ? NSRect(x: 0, y: 0, width: 100, height: 100) : nil)
            return [:]
        case "pause":
            island.setPaused(a["on"] as? Bool ?? true)
            return state()
        case "setting":
            guard let id = a["id"] as? String, let row = SettingsModel.row(id) else { return fail("no such setting") }
            let value: SettingValue
            if let b = a["value"] as? Bool, row.control == .toggle { value = .bool(b) } else if let n = a["value"] as? Double,
                case .slider = row.control { value = .number(n) } else if let s = a["value"] as? String { value = .string(s) } else {
                return fail("that value doesn't fit this setting")
            }
            let written = app.settings.apply(id, value)
            island.finishAnimation()
            var s = state()
            s["written"] = written
            return s
        case "settings":
            if a["open"] as? Bool ?? true { app.settings.show(page: a["page"] as? String) } else { app.settings.close() }
            // What stands below the page's settings about macOS' permissions, and a press on the button there.
            if let id = a["press"] as? String { app.settings.pressNeed(id) }
            if let id = a["folder"] as? String { app.settings.pickFolder(for: id) }
            if let id = a["button"] as? String, !app.settings.press(button: id) { return fail("no such button on this page") }
            // A key pressed there: its number, and what is held with it.
            if let k = a["key"] as? [Int], k.count == 2 { app.settings.pressed(UInt16(k[0]), NSEvent.ModifierFlags(rawValue: UInt(k[1]))) }
            app.settings.lookAtPermissions()
            return ["visible": app.settings.isVisible, "page": app.settings.page, "needs": app.settings.needs.mapValues { ["text": $0.text, "button": $0.button ?? ""] }]
        case "config":
            var out: [String: Any] = [:]
            for (k, v) in SettingsModel.values(app.store.config) {
                switch v {
                case .bool(let b): out[k] = b
                case .string(let s): out[k] = s
                case .number(let n): out[k] = n
                }
            }
            return ["values": out, "problems": app.store.problems.map(\.description), "panels": app.store.config.panels]
        case "panel":
            guard let id = (a["tab"] as? String).flatMap(PanelID.init(rawValue:)), let panel = island.panel(id) else {
                return fail("no such tab")
            }
            if let action = a["act"] as? String {
                panel.act(Action(parsing: action))
                island.canvas.display()
            }
            return ["panel": panel.debugState()]
        case "opened":
            let all = opened
            opened.removeAll()
            return ["urls": all]
        case "service":
            return AppServices.e2e(a, app)
        case "quit":
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return [:]
        default:
            return fail("unknown command \(cmd)")
        }
    }

    static let clockMoved = NSNotification.Name("dev.condu.mac.clockMoved")

    private func hitNames() -> [String] {
        var seen: [String] = []
        for r in app.island.canvas.hits.regions where !seen.contains(r.action.description) { seen.append(r.action.description) }
        return seen
    }

    private func state() -> [String: Any] {
        let island = app.island!
        island.canvas.display()
        let r = island.layout.rect
        let f = island.window.frame
        let s = island.screen
        var out: [String: Any] = [
            "open": island.isOpen,
            "size": island.size.rawValue,
            "tab": island.active.rawValue,
            "tabs": island.config.panelOrder.map(\.rawValue),
            "rect": [r.x, r.y, r.w, r.h],
            "content": [island.layout.content.x, island.layout.content.y, island.layout.content.w, island.layout.content.h],
            "window": [Double(f.minX), Double(f.minY), Double(f.width), Double(f.height)],
            "visible": island.window.isVisible,
            "paused": island.paused,
            "animating": island.animating,
            "ticking": island.ticking,
            "keptFrames": island.keptFrames,
            "surface": (island.canvas.layer?.contents as? IOSurface).map { [$0.width, $0.height] } ?? [],
            "bars": ["moving": island.bars.moving, "heights": island.bars.heights],
            "hanging": island.layout.hanging,
            "theme": ["tint": island.theme.tint.hex, "accent": island.theme.accent.hex, "backdrop": island.theme.backdrop.rawValue],
            "screen": ["id": s.id, "width": s.width, "height": s.height, "notchX": s.notchX, "notchWidth": s.notchWidth,
                       "notchHeight": s.notchHeight, "menuBarHeight": s.menuBarHeight, "scale": s.scale],
            "hits": hitNames(),
            "fields": island.canvas.fieldIDs,
            "language": I18n.shared.lang.rawValue,
            "dataDir": FileGate.shared.dataDir.path,
            "process": Int(ProcessInfo.processInfo.processIdentifier),
            "loginUntold": AppServices.loginUntold,
            "update": AppServices.updater.map { "\($0.state)" } ?? "",
        ]
        if let p = island.page { out["page"] = p.debugState() }
        if let p = island.popup { out["popup"] = ["title": p.title, "body": p.body] }
        return out
    }
}
