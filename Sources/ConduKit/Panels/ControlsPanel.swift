// The Quick Controls tab: eight tiles (Wi-Fi, Bluetooth, dark mode, the
// microphone, and four that open their page of System Settings), the volume
// with the sound outputs to choose from, and two lists: the Wi-Fi networks
// in range and the paired Bluetooth devices.
//
// Only public ways are used. Where macOS has none (switching Bluetooth
// itself, Night Shift, Focus, the brightness), the tile opens that page of
// System Settings instead. The Mac is read while the tab is open; closed,
// nothing here listens to anything.

import AppKit
import ConduCore

final class ControlsPanel: Panel {
    struct Kept: Codable, Equatable {
        /// The user opened the Bluetooth list once: from then on Bluetooth may be asked, as long as macOS allows it.
        var bluetooth = false
    }

    private enum Detail: Equatable {
        case none, wifi, bluetooth
    }

    /// Posted when Bluetooth may have become readable: its list was opened, or macOS has then allowed it.
    static let usedBluetooth = NSNotification.Name("dev.condu.mac.usedBluetooth")

    private var state = ControlsState()
    private var detail = Detail.none
    private var networks: [WifiNetwork] = []
    private var devices: [BluetoothDevice] = []
    private var looking = false
    /// macOS' question about System Events may be on the screen.
    private var asking = false
    private var busy: Set<String> = []
    private var note: (words: String, until: Int)?
    private var kept = Kept()
    private var loaded = false
    private var tokens: [(String, Int)] = []
    private var open = false
    private var dragging: Double?
    private var listTimer: Timer?
    /// Whether macOS tells the networks' names, as of the last look. (Not asked at every draw: it takes a while.)
    private var names = Permission.unknown
    private var file: ConduCore.Kept<Kept> { ControlsPanel.file(host.gate) }
    static func file(_ gate: FileGate) -> ConduCore.Kept<Kept> { ConduCore.Kept("controls.json", gate: gate) }

    init(host: PanelHost) {
        super.init(id: .controls, host: host)
    }

    private var s: Services { host.services }

    private func load() {
        guard !loaded else { return }
        loaded = true
        kept = file.load(Kept())
    }

    // MARK: Reading the Mac, only while open

    override func opened() {
        load()
        open = true
        detail = .none
        note = nil
        scroll.jump(to: 0)
        watch()
        read()
    }

    override func closed() {
        open = false
        dragging = nil
        unwatch()
        listTimer?.invalidate()
        listTimer = nil
        networks = []
        devices = []
        busy = []
    }

    /// Bluetooth is read once its list was used and macOS allows it; while
    /// the list is open also when it doesn't yet: that brings up its question.
    private var readsBluetooth: Bool {
        guard kept.bluetooth else { return false }
        let permission = s.bluetooth.permission
        return permission == .allowed || (permission == .unasked && detail == .bluetooth)
    }

    private func watch() {
        unwatch()
        // (Settings shows the Bluetooth list also while a paused island doesn't open.)
        guard open else { return }
        let again: () -> Void = { [weak self] in
            self?.read()
            self?.namesCame()
            self?.host.redraw()
        }
        let sound: (AudioChange) -> Void = { [weak self] change in
            if change == .volume { self?.readVolume() } else { self?.readSound() }
            self?.host.redraw()
        }
        tokens = [("audio", s.audio.watch(sound)), ("wifi", s.wifi.watch { _ in again() }), ("power", s.power.watch { _ in again() })]
        if readsBluetooth { tokens.append(("bluetooth", s.bluetooth.watch { _ in again() })) }
    }

    private func unwatch() {
        for (what, token) in tokens {
            switch what {
            case "audio": s.audio.unwatch(token)
            case "wifi": s.wifi.unwatch(token)
            case "power": s.power.unwatch(token)
            default: s.bluetooth.unwatch(token)
            }
        }
        tokens = []
    }

    private func read() {
        state = ControlsState()
        readSound()
        state.wifiOn = s.wifi.on
        state.wifiName = s.wifi.name
        state.wifiJoined = s.wifi.joined
        state.dark = s.appearance.dark
        state.battery = s.power.battery()
        if readsBluetooth {
            state.bluetoothOn = s.bluetooth.on
            let all = s.bluetooth.devices()
            state.bluetoothConnected = all.filter { $0.connected }.map { $0.name }
            if detail == .bluetooth { devices = ControlsLogic.devices(all) }
        }
    }

    private func readSound() {
        readVolume()
        state.outputs = s.audio.outputs()
        state.micMuted = s.audio.micMuted
    }

    /// Only this at every step of a drag: the rest takes long to ask for.
    private func readVolume() {
        state.volume = s.audio.volume
        state.muted = s.audio.muted
    }

    /// The networks in range are looked for in the background, now and every few seconds while their list is open.
    private func lookForNetworks() {
        guard detail == .wifi, !looking else { return }
        looking = true
        let wifi = s.wifi, work = s.work
        let joined = state.wifiName
        work.run { [weak self] in
            let found = wifi.networks()
            work.main {
                guard let self = self else { return }
                self.looking = false
                guard self.open, self.detail == .wifi else { return }
                self.networks = ControlsLogic.networks(found, connectedTo: joined)
                self.host.redraw()
            }
        }
    }

    /// The Location question was just answered with yes: the list fills now, not at its next look.
    private func namesCame() {
        guard detail == .wifi else { return }
        let before = names
        names = s.wifi.namesPermission
        if names == .allowed, before != .allowed { lookForNetworks() }
    }

    private func paceLists() {
        listTimer?.invalidate()
        listTimer = nil
        guard open else { return }
        if detail == .bluetooth, s.bluetooth.permission == .unasked {
            waitForBluetooth()
            return
        }
        guard detail == .wifi else { return }
        listTimer = Timer.main(ControlsLogic.listEvery, repeats: true, tolerance: 1) { [weak self] _ in
            self?.namesCame()
            self?.lookForNetworks()
        }
    }

    /// macOS' question is on the screen: looks every half second whether it was answered.
    private func waitForBluetooth() {
        listTimer = Timer.main(0.5, repeats: true, tolerance: 0.2) { [weak self] _ in self?.lookAtBluetooth() }
    }

    /// (Internal, for the tests.)
    func lookAtBluetooth() {
        guard detail == .bluetooth, s.bluetooth.permission != .unasked else { return }
        listTimer?.invalidate()
        listTimer = nil
        watch()
        read()
        NotificationCenter.default.post(name: ControlsPanel.usedBluetooth, object: nil)
        host.redraw()
    }

    // MARK: Drawing

    override func draw(_ p: Painter, _ r: Rect) {
        switch detail {
        case .none:
            let (right, left) = r.cutRight(min(190, r.w * 0.37))
            drawTiles(p, left.cutRight(8).1)
            drawSound(p, right)
        case .wifi: drawWifi(p, r)
        case .bluetooth: drawBluetooth(p, r)
        }
        if let n = note {
            if n.until > nowMs {
                // Up to three lines: these say what to do about it.
                let size = p.measure(n.words, size: 11, weight: .semibold, width: r.w - 40, lines: 3)
                let pill = Rect(x: r.midX - (size.w + 28) / 2, y: r.maxY - size.h - 18, w: size.w + 28, h: size.h + 14)
                p.fill(pill, RGBA(0x14, 0x14, 0x16, 0xF2), radius: 12)
                p.text(n.words, in: Rect(x: pill.x + 14, y: pill.y + 6, w: size.w + 2, h: size.h + 4), size: 11, weight: .semibold, color: Painter.orange,
                       align: .centre, lines: 3, top: true)
            } else {
                note = nil
            }
        }
    }

    private func drawTiles(_ p: Painter, _ r: Rect) {
        let tiles = ControlsLogic.tiles(state)
        let rows = r.rows(2, gap: 6)
        for (i, tile) in tiles.enumerated() where i < 8 {
            let cell = rows[i / 4].columns(4, gap: 6)[i % 4]
            p.fill(cell, tile.on ? p.accent.alpha(0.16) : p.veil(0.06), radius: 12)
            p.hit(cell, Action("ctl.tile", tile.id.rawValue), radius: 12)
            let inner = cell.inset(dx: 6, dy: 7)
            let spot = Rect(x: inner.x, y: inner.y, w: 28, h: 28)
            p.fill(spot, tile.on ? p.accent : p.veil(0.10), radius: 14)
            p.symbol(tile.symbols, in: spot, size: 13, color: tile.on ? p.onAccent : p.text, weight: .medium)
            // A small arrow on those that lead elsewhere.
            if tile.kind != .toggle {
                p.symbol(tile.kind == .list ? "chevron.right" : "arrow.up.forward", in: Rect(x: inner.maxX - 12, y: inner.y + 2, w: 12, h: 12), size: 7.5,
                         color: p.subtext.alpha(0.7), weight: .semibold)
            }
            // The name may take two lines; what it says of itself sits under it.
            let label = tile.plain ? tile.label : tr(tile.label)
            let detailWords = tile.detail.isEmpty ? "" : (tile.detail.first?.isNumber == true ? tile.detail.replacingOccurrences(of: "charging", with: tr("charging")) : tr(tile.detail))
            let detailH = detailWords.isEmpty ? 0.0 : 13.0
            // Smaller rather than a word broken in two: its longest word sets the size.
            let widest = label.split(separator: " ").map { p.measure(String($0), size: 10.5, weight: .semibold).w }.max() ?? 1
            let size = clamp(10.5 * (inner.w - 1) / max(1, widest), 8, 10.5)
            let labelH = min(inner.h - 32 - detailH, p.measure(label, size: size, weight: .semibold, width: inner.w, lines: 2).h + 1)
            p.text(label, in: Rect(x: inner.x, y: inner.maxY - detailH - labelH, w: inner.w, h: labelH), size: size, weight: .semibold, lines: 2, top: true)
            p.text(detailWords, in: Rect(x: inner.x, y: inner.maxY - detailH, w: inner.w, h: max(1.5, detailH)), size: 9.5, color: p.subtext, digits: true)
        }
    }

    private func drawSound(_ p: Painter, _ r: Rect) {
        p.card(r)
        let inner = r.inset(dx: 10, dy: 8)
        let (head, afterHead) = inner.cutTop(18)
        p.heading(tr("Volume"), in: head)
        let (row, afterRow) = afterHead.cutTop(4).1.cutTop(26)
        if let level = dragging ?? state.volume {
            p.text(state.muted ? tr("Muted") : ControlsLogic.percent(level), in: head, size: 10.5, weight: .medium, color: p.subtext, align: .right, digits: true)
            let (icon, bar) = row.cutLeft(28)
            p.iconButton(ControlsLogic.speaker(level, muted: state.muted), in: icon.centred(w: 26, h: 26), Action("ctl.mute"), active: state.muted, size: 11.5)
            p.slider(in: bar.cutLeft(6).1.cutRight(6).1, value: state.muted ? 0 : level, Action("ctl.volume"))
        } else {
            p.text(tr("Not adjustable on this output"), in: row, size: 10.5, color: p.subtext)
        }
        let (title, list) = afterRow.cutTop(8).1.cutTop(18)
        p.heading(tr("Sound output"), in: title)
        guard !state.outputs.isEmpty else {
            p.text(tr("No output device"), in: list.cutTop(22).0, size: 11, color: p.subtext)
            return
        }
        let rowH = 24.0
        p.scroll(in: list, contentHeight: Double(state.outputs.count) * rowH, &scroll) { offset in
            for (i, d) in state.outputs.enumerated() {
                let line = Rect(x: list.x, y: list.y + Double(i) * rowH - offset, w: list.w - 5, h: rowH - 2)
                guard line.maxY > list.y, line.y < list.maxY else { continue }
                if d.isDefault { p.fill(line, p.veil(0.08), radius: 7) }
                p.hit(line, Action("ctl.output", String(d.id)), radius: 7)
                let (check, name) = line.inset(dx: 6, dy: 0).cutRight(16)
                p.text(d.name, in: name, size: 11.5, weight: d.isDefault ? .semibold : .regular)
                if d.isDefault { p.symbol("checkmark", in: check, size: 8.5, color: p.accent, weight: .bold) }
            }
        }
    }

    /// The head of a list: back, its name, and what goes at the right.
    private func drawListHead(_ p: Painter, _ r: Rect, _ title: String) -> Rect {
        let (back, rest) = r.cutLeft(28)
        p.iconButton("chevron.left", in: back.centred(w: 24, h: 24), Action("ctl.back"), size: 10.5)
        p.text(title, in: rest.cutLeft(4).1, size: 13.5, weight: .semibold)
        return rest
    }

    private func moreButton(_ p: Painter, _ r: Rect, _ label: String) {
        let w = min(r.w, p.measure(label, size: 11, weight: .medium).w + 24)
        p.button(label, in: Rect(x: r.x, y: r.y + 2, w: w, h: r.h - 4), Action("ctl.more"), size: 11)
    }

    private func drawWifi(_ p: Painter, _ r: Rect) {
        let (head, afterHead) = r.cutTop(26)
        let rest = drawListHead(p, head, tr("Wi-Fi"))
        if let on = state.wifiOn { p.toggle(in: rest.cutRight(44).0, on: on, Action("ctl.wifiPower")) }
        let (foot, list) = afterHead.cutTop(6).1.cutBottom(28)
        moreButton(p, foot, tr("More Wi-Fi settings"))
        let body = list.cutBottom(4).1
        if state.wifiOn != true {
            p.empty("wifi.slash", state.wifiOn == nil ? tr("No Wi-Fi on this Mac") : tr("Wi-Fi is off"), in: body)
            return
        }
        if names == .unknown {
            p.text(tr("Looking…"), in: body.centred(w: body.w, h: 20), size: 12, color: p.subtext, align: .centre)
            return
        }
        if names != .allowed {
            // Without the names there is nothing to list.
            p.ask("location.slash", tr("macOS doesn't tell the names of networks"),
                  tr("It counts them as your location. Allow Location for Condu to list them."),
                  button: names == .refused ? tr("Open System Settings…") : tr("Allow…"), Action("ctl.names"), in: body)
            return
        }
        if networks.isEmpty {
            p.text(looking ? tr("Looking…") : tr("No networks found"), in: body.centred(w: body.w, h: 20), size: 12, color: p.subtext, align: .centre)
            return
        }
        let rowH = 30.0
        p.scroll(in: body, contentHeight: Double(networks.count) * rowH, &scroll) { offset in
            for (i, n) in networks.enumerated() {
                let line = Rect(x: body.x, y: body.y + Double(i) * rowH - offset, w: body.w - 6, h: rowH - 3)
                guard line.maxY > body.y, line.y < body.maxY else { continue }
                p.fill(line, n.connected ? p.accent.alpha(0.14) : p.veil(0.05), radius: 9)
                let (icon, rest) = line.inset(dx: 8, dy: 0).cutLeft(22)
                p.symbol("wifi", in: icon, size: 11.5, color: ControlsLogic.bars(n.signal) == 3 ? p.text : p.subtext.alpha(ControlsLogic.bars(n.signal) == 2 ? 1 : 0.6))
                let words = n.connected ? (n.secured ? tr("Connected, secured") : tr("Connected")) : (n.secured ? tr("Secured") : tr("Open network"))
                let ww = min(rest.w * 0.5, p.measure(words, size: 10.5).w + 4)
                let (state, name) = rest.cutRight(ww)
                p.text(n.name, in: name.cutLeft(6).1.cutRight(6).1, size: 12, weight: n.connected ? .semibold : .regular)
                p.text(words, in: state, size: 10.5, color: n.connected ? p.accent : p.subtext, align: .right)
            }
        }
    }

    private func drawBluetooth(_ p: Painter, _ r: Rect) {
        let (head, afterHead) = r.cutTop(26)
        _ = drawListHead(p, head, tr("Bluetooth"))
        let (foot, list) = afterHead.cutTop(6).1.cutBottom(28)
        moreButton(p, foot, tr("More Bluetooth settings"))
        let body = list.cutBottom(4).1
        switch s.bluetooth.permission {
        case .refused:
            p.ask("lock", tr("Condu may not see your Bluetooth devices"), tr("Allow it in System Settings, Privacy & Security, Bluetooth."),
                  button: tr("Open System Settings…"), Action("ctl.allowBluetooth"), in: body)
            return
        case .unasked:
            p.empty("dot.radiowaves.left.and.right", tr("Answer macOS' question…"), tr("Your devices show here when Condu may use Bluetooth."), in: body)
            return
        case .allowed, .unknown: break
        }
        if state.bluetoothOn != true {
            p.empty("dot.radiowaves.left.and.right", state.bluetoothOn == nil ? tr("Bluetooth can't be asked on this Mac") : tr("Bluetooth is off"),
                    tr("It is switched on and off in System Settings."), in: body)
            return
        }
        if devices.isEmpty {
            p.text(tr("No paired devices"), in: body.centred(w: body.w, h: 20), size: 12, color: p.subtext, align: .centre)
            return
        }
        let rowH = 32.0
        p.scroll(in: body, contentHeight: Double(devices.count) * rowH, &scroll) { offset in
            for (i, d) in devices.enumerated() {
                let line = Rect(x: body.x, y: body.y + Double(i) * rowH - offset, w: body.w - 6, h: rowH - 3)
                guard line.maxY > body.y, line.y < body.maxY else { continue }
                p.fill(line, d.connected ? p.accent.alpha(0.14) : p.veil(0.05), radius: 9)
                let inner = line.inset(dx: 8, dy: 0)
                let working = busy.contains(d.id)
                let label = working ? tr("Working on it…") : (d.connected ? tr("Disconnect") : tr("Connect"))
                let bw = p.measure(label, size: 10.5, weight: .medium).w + 20
                let (button, rest) = inner.cutRight(bw)
                if working { p.text(label, in: button, size: 10.5, color: p.subtext, align: .centre) } else {
                    p.button(label, in: button.inset(dx: 0, dy: 4), Action("ctl.bt", d.id), size: 10.5)
                }
                let words = d.connected ? (d.battery.map { "\(tr("Connected")) · \($0)%" } ?? tr("Connected")) : tr("Paired")
                let ww = min(rest.w * 0.45, p.measure(words, size: 10.5, digits: true).w + 10)
                let (state, name) = rest.cutRight(ww)
                p.text(d.name, in: name.cutRight(6).1, size: 12, weight: d.connected ? .semibold : .regular)
                p.text(words, in: state.cutRight(8).1, size: 10.5, color: d.connected ? p.accent : p.subtext, align: .right, digits: true)
            }
        }
    }

    // MARK: What happens

    private func say(_ words: String) {
        note = (words, nowMs + 4000)
        redraw(after: 4000)
    }

    private func openSettings(_ page: SystemSettings.Page) { openSettings(page.rawValue) }

    private func openSettings(_ address: String) {
        if let url = URL(string: address) { host.open(url) }
        host.collapse()
    }

    private func tile(_ id: ControlTileID) {
        switch id {
        case .wifi:
            detail = .wifi
            names = s.wifi.namesPermission
            scroll.jump(to: 0)
            lookForNetworks()
            paceLists()
        case .bluetooth:
            detail = .bluetooth
            let first = !kept.bluetooth
            if first {
                kept.bluetooth = true
                file.save(kept)
            }
            scroll.jump(to: 0)
            // (Not listened to before its list was used, nor while macOS hadn't allowed it.)
            let listened = tokens.contains { $0.0 == "bluetooth" }
            if !listened { watch() }
            read()
            // Also when the list was used long ago: macOS may have forgotten its permission, and `watch` or `read`
            // above then waited for the user's answer, so that nobody else has heard of it.
            if first || !listened { NotificationCenter.default.post(name: ControlsPanel.usedBluetooth, object: nil) }
            paceLists()
        case .dark:
            if s.appearance.permission == .allowed { setDark(!state.dark, allowed: true) } else { askForDark(!state.dark) }
        case .mic:
            guard let muted = state.micMuted else {
                openSettings(.sound)
                return
            }
            s.audio.setMicMuted(!muted)
            read()
        case .nightShift, .display: openSettings(.displays)
        case .focus: openSettings(.focus)
        case .battery: openSettings(.battery)
        }
    }

    private func setDark(_ want: Bool, allowed: Bool) {
        if allowed, s.appearance.setDark(want) { state.dark = want } else {
            say(tr("macOS didn't let Condu switch it. Allow System Events for Condu under Privacy & Security, Automation."))
        }
    }

    /// The user's click: macOS may ask now. Its window waits for the answer, so in the background; the script, which must run
    /// on the main thread, only once it is sure not to bring it up.
    private func askForDark(_ want: Bool) {
        guard !asking else { return }
        asking = true
        let appearance = s.appearance, work = s.work
        work.run { [weak self] in
            let answer = appearance.request()
            work.main {
                guard let self = self else { return }
                self.asking = false
                self.setDark(want, allowed: answer == .allowed)
                self.host.redraw()
            }
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "ctl.tile":
            guard let id = ControlTileID(rawValue: action.arg) else { return }
            tile(id)
        case "ctl.mute":
            s.audio.setMuted(!state.muted)
            read()
        case "ctl.output":
            guard let id = UInt32(action.arg) else { return }
            s.audio.setOutput(id)
            read()
        case "ctl.back":
            detail = .none
            networks = []
            devices = []
            scroll.jump(to: 0)
            paceLists()
        case "ctl.wifiPower":
            guard let on = state.wifiOn else { return }
            if s.wifi.setPower(!on) {
                read()
                networks = []
                lookForNetworks()
            } else {
                say(tr("macOS didn't let Condu switch Wi-Fi. Use its own Wi-Fi settings."))
            }
        case "ctl.names":
            // (Answered with no before: macOS wouldn't ask again and the button would do nothing.)
            if s.wifi.namesPermission == .refused { openSettings(.location) } else { s.wifi.askForNames() }
        case "ctl.allowBluetooth": openSettings(.bluetoothPrivacy)
        case "ctl.more":
            openSettings(detail == .bluetooth ? SystemSettings.Page.bluetooth.rawValue : SettingsPages.address(.wifi, modern: SystemSettings.modern))
        case "ctl.bt": link(action.arg)
        default: return
        }
        host.redraw()
    }

    /// Connects or disconnects a paired device, in the background.
    private func link(_ id: String) {
        guard let d = devices.first(where: { $0.id == id }), !busy.contains(id) else { return }
        busy.insert(id)
        host.redraw()
        let bluetooth = s.bluetooth, work = s.work, name = d.name, connect = !d.connected
        work.run { [weak self] in
            var ok = connect ? bluetooth.connect(id) : bluetooth.disconnect(id)
            // macOS says "done" at once and takes a second or two to do it (to disconnect, above all):
            // "Working on it…" stays until the device really is where it was told to be.
            func there() -> Bool { work.onMain { bluetooth.devices().first { $0.id == id }?.connected == connect } }
            var looks = 0
            while ok, !there() {
                looks += 1
                work.pause(ControlsLogic.linkEvery)
                if looks >= ControlsLogic.linkLooks {
                    ok = there()
                    break
                }
            }
            work.main {
                guard let self = self else { return }
                self.busy.remove(id)
                let failed = trf(connect ? "{} didn't connect. Is it switched on and near?" : "{} didn't disconnect.", name)
                guard self.open else {
                    if !ok {
                        self.host.show(Popup(kind: .message, symbols: ["dot.radiowaves.left.and.right"], title: failed,
                                             action: Action("tab", PanelID.controls.rawValue), canWait: true))
                    }
                    return
                }
                if !ok { self.say(failed) }
                self.read()
                self.host.redraw()
            }
        }
    }

    /// The volume is dragged: the Mac follows while the line moves.
    override func press(_ press: Press) {
        guard press.action.id == "ctl.volume" else {
            super.press(press)
            return
        }
        if state.muted { s.audio.setMuted(false) }
        s.audio.setVolume(press.fraction)
        dragging = press.phase == .up ? nil : press.fraction
        readVolume()
        host.redraw()
    }

    override func key(_ key: Key) -> Bool {
        guard detail != .none, key == .escape else { return false }
        act(Action("ctl.back"))
        return true
    }

    override func debugState() -> [String: Any] {
        load()
        var out: [String: Any] = ["detail": detail == .none ? "" : (detail == .wifi ? "wifi" : "bluetooth"), "muted": state.muted, "outputs": state.outputs.count,
                                  "dark": state.dark, "networks": networks.count, "devices": devices.count, "busy": busy.count,
                                  "bluetoothUsed": kept.bluetooth, "watching": tokens.map { $0.0 }, "note": note != nil]
        if let v = state.volume { out["volume"] = Int((v * 100).rounded()) }
        if let w = state.wifiOn { out["wifi"] = w }
        if let m = state.micMuted { out["micMuted"] = m }
        if let b = state.battery { out["battery"] = b.percent }
        out["on"] = ControlsLogic.tiles(state).filter { $0.on }.map { $0.id.rawValue }
        return out
    }
}
