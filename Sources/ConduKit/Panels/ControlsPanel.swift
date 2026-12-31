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
    /// Counts the looks at Wi-Fi and Bluetooth: only the last one's answer is taken.
    private var radioLooks = 0
    /// Whether macOS lets Condu use Bluetooth, as of the last look. (Not asked at every draw either: some 35 ms.)
    private var mayBluetooth = Permission.unknown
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
        // (Asked anew each time: macOS may have forgotten it, and Bluetooth used on yesterday's yes would bring up its question.)
        mayBluetooth = .unknown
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
        kept.bluetooth && (mayBluetooth == .allowed || (mayBluetooth == .unasked && detail == .bluetooth))
    }

    private func watch() {
        unwatch()
        // (Settings shows the Bluetooth list also while a paused island doesn't open.)
        guard open else { return }
        let sound: (AudioChange) -> Void = { [weak self] change in
            if change == .volume { self?.readVolume() } else { self?.readSound() }
            self?.host.redraw()
        }
        tokens = [("audio", s.audio.watch(sound)), ("wifi", s.wifi.watch { [weak self] _ in self?.again() }), ("power", s.power.watch { [weak self] _ in self?.again() })]
        watchBluetooth()
    }

    /// Listened to or not, as `readsBluetooth` says; the rest goes on as it is.
    private func watchBluetooth() {
        let listens = tokens.firstIndex { $0.0 == "bluetooth" }
        if readsBluetooth, open, listens == nil { tokens.append(("bluetooth", s.bluetooth.watch { [weak self] _ in self?.again() })) } else if !readsBluetooth, let i = listens {
            s.bluetooth.unwatch(tokens.remove(at: i).1)
        }
    }

    private func again() {
        read()
        namesCame()
        host.redraw()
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
        let before = state
        state = ControlsState()
        readSound()
        (state.wifiOn, state.wifiName, state.wifiJoined) = (before.wifiOn, before.wifiName, before.wifiJoined)
        (state.bluetoothOn, state.bluetoothConnected) = (before.bluetoothOn, before.bluetoothConnected)
        state.dark = s.appearance.dark
        state.battery = s.power.battery()
        if readsBluetooth { readBluetooth() }
        readRadios()
    }

    private func readBluetooth() {
        state.bluetoothOn = s.bluetooth.on
        let all = s.bluetooth.devices()
        state.bluetoothConnected = all.filter { $0.connected }.map { $0.name }
        if detail == .bluetooth { devices = ControlsLogic.devices(all) }
    }

    /// In the background: macOS takes up to 90 ms to say how Wi-Fi is and whether Bluetooth may be used, and the
    /// island stood still for them each time the tab opened. Until it has, what was known before stands.
    private func readRadios() {
        radioLooks += 1
        let look = radioLooks, wifi = s.wifi, bluetooth = s.bluetooth, asks = kept.bluetooth, work = s.work
        work.run { [weak self] in
            let (on, name, joined) = (wifi.on, wifi.name, wifi.joined)
            let may = asks ? bluetooth.permission : .unknown
            work.main {
                guard let self = self, self.radioLooks == look else { return }
                (self.state.wifiOn, self.state.wifiName, self.state.wifiJoined) = (on, name, joined)
                if self.open, asks, may != self.mayBluetooth {
                    self.mayBluetooth = may
                    self.watchBluetooth()
                    if self.readsBluetooth { self.readBluetooth() } else { (self.state.bluetoothOn, self.state.bluetoothConnected) = (nil, []) }
                }
                self.host.redraw()
            }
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
        if detail == .bluetooth, mayBluetooth == .unasked {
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
        guard detail == .bluetooth else { return }
        mayBluetooth = s.bluetooth.permission
        guard mayBluetooth != .unasked else { return }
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
            let wide = r.w >= 560
            let (right, left) = r.cutRight(wide ? 234 : 172)
            drawTiles(p, left.cutRight(wide ? 30 : 14).1)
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
        let rows = r.rows(2, gap: 4)
        for (i, tile) in tiles.enumerated() where i < 8 {
            let cell = rows[i / 4].columns(4, gap: 6)[i % 4]
            p.hit(cell, Action("ctl.tile", tile.id.rawValue), radius: 16)
            let spot = Rect(x: cell.midX - 24, y: cell.y + 3, w: 48, h: 48), words = cell.inset(dx: 2, dy: 0)
            p.fill(spot, tile.on ? p.accent : p.veil(0.10), radius: 24)
            p.symbol(tile.symbols, in: spot, size: 19, color: tile.on ? p.onAccent : p.text, weight: .medium)
            // A small arrow on those that lead to System Settings.
            if tile.kind == .settings {
                let badge = Rect(x: spot.maxX - 15, y: spot.y - 2, w: 18, h: 18)
                p.fill(badge, p.theme.tint.alpha(1), radius: 9)
                p.fill(badge, p.veil(0.22), radius: 9)
                p.symbol("arrow.up.forward", in: badge, size: 8, weight: .bold)
            }
            // The name may take two lines; what it says of itself sits under it. Smaller rather than a word broken in two.
            let label = tr(tile.label)
            let size = label.split(separator: " ").map { p.size(of: String($0), upTo: 12, in: words.w - 1, weight: .semibold) }.min() ?? 12
            let labelH = min(30, p.measure(label, size: size, weight: .semibold, width: words.w, lines: 2).h + 1)
            let (labelR, below) = words.cutTop(spot.maxY + 4 - cell.y).1.cutTop(labelH)
            p.text(label, in: labelR, size: size, weight: .semibold, align: .centre, lines: 2, top: true)
            guard !tile.detail.isEmpty else { continue }
            let detail = tile.plain ? tile.detail : (tile.detail.first?.isNumber == true ? tile.detail.replacingOccurrences(of: "charging", with: tr("charging")) : tr(tile.detail))
            let small = tile.plain ? 11 : p.size(of: detail, upTo: 11, in: words.w - 1, weight: .regular)
            p.text(detail, in: below.cutTop(14).0, size: small, color: p.subtext, align: .centre, digits: true)
        }
    }

    private func drawSound(_ p: Painter, _ r: Rect) {
        let (bar, afterBar) = r.cutTop(40)
        p.fill(bar, p.veil(0.10), radius: 20)
        if let level = dragging ?? state.volume {
            let shown = state.muted ? 0 : clamp(level, 0, 1)
            func words(_ ink: RGBA) {
                p.symbol(ControlsLogic.speaker(level, muted: state.muted), in: Rect(x: bar.x + 10, y: bar.y, w: 24, h: 40), size: 15, color: ink, weight: .medium)
                p.text(state.muted ? tr("Muted") : ControlsLogic.percent(level), in: bar.cutLeft(44).1.cutRight(14).1, size: 13, weight: .bold, color: ink,
                       align: .right, digits: true)
            }
            words(p.text)
            // What the bar covers is written again on its colour.
            let full = bar.cutLeft(bar.w * shown).0
            if shown > 0 {
                p.clip(bar, radius: 20) {
                    p.clip(full) {
                        p.fill(full, p.accent)
                        words(p.onAccent)
                    }
                }
            }
            p.hit(bar, Action("ctl.volume"), hover: false)
            p.hit(bar.cutLeft(40).0, Action("ctl.mute"), radius: 20)
        } else {
            p.text(tr("Not adjustable on this output"), in: bar.inset(dx: 14, dy: 0), size: 11, color: p.subtext, align: .centre, lines: 2)
        }
        let (title, list) = afterBar.cutTop(12).1.cutTop(22)
        p.text(tr("Sound output"), in: title, size: 12, weight: .medium, color: p.subtext)
        guard !state.outputs.isEmpty else {
            p.text(tr("No output device"), in: list.cutTop(22).0, size: 12, color: p.subtext)
            return
        }
        let rowH = 30.0
        p.scroll(in: list, contentHeight: Double(state.outputs.count) * rowH, &scroll) { offset in
            for (i, d) in state.outputs.enumerated() {
                let line = Rect(x: list.x, y: list.y + Double(i) * rowH - offset, w: list.w - 5, h: rowH - 2)
                guard line.maxY > list.y, line.y < list.maxY else { continue }
                if d.isDefault { p.fill(line, p.veil(0.10), radius: 14) }
                p.hit(line, Action("ctl.output", String(d.id)), radius: 14)
                let (check, name) = line.inset(dx: 11, dy: 0).cutRight(18)
                p.text(d.name, in: name, size: 12.5, weight: d.isDefault ? .semibold : .regular)
                if d.isDefault { p.symbol("checkmark", in: check, size: 10, color: p.accent, weight: .bold) }
            }
        }
    }

    /// The left side of a list: back, its name, a switch where there is one, and the way to System Settings. Gives back the room for the list.
    private func drawSide(_ p: Painter, _ r: Rect, _ title: String, on: Bool?, more: String) -> Rect {
        let wide = r.w >= 560
        let (side, list) = r.cutLeft(wide ? 176 : 150)
        let (head, _) = side.cutTop(32)
        p.iconButton("chevron.left", in: Rect(x: head.x - 7, y: head.midY - 13, w: 26, h: 26), Action("ctl.back"), size: 13)
        let name = head.cutLeft(22).1
        p.headline(title, in: on == nil ? name : name.cutRight(42).1, size: 26)
        if let on = on { p.toggle(in: head.cutRight(40).0, on: on, Action("ctl.wifiPower")) }
        let size = p.size(of: more, upTo: 12, in: side.w - 24)
        let w = min(side.w, p.measure(more, size: size, weight: .medium).w + 24)
        p.button(more, in: Rect(x: side.x, y: side.maxY - 28, w: w, h: 28), Action("ctl.more"), size: size)
        return list.cutLeft(wide ? 26 : 14).1
    }

    private func drawWifi(_ p: Painter, _ r: Rect) {
        let body = drawSide(p, r, tr("Wi-Fi"), on: state.wifiOn, more: tr("Wi-Fi settings"))
        if state.wifiOn != true {
            p.quiet(state.wifiOn == nil ? tr("No Wi-Fi on this Mac") : tr("Wi-Fi is off"), "", in: body)
            return
        }
        // Without the names there is nothing to list.
        guard names == .allowed else {
            if names == .unknown { p.quiet("", tr("Looking…"), in: body) } else {
                p.quiet(tr("macOS doesn't tell the names of networks"), tr("It counts them as your location. Allow Location for Condu to list them."),
                        [(names == .refused ? tr("Open System Settings…") : tr("Allow…"), Action("ctl.names"))], style: .accent, in: body)
            }
            return
        }
        if networks.isEmpty {
            p.quiet("", looking ? tr("Looking…") : tr("No networks found"), in: body)
            return
        }
        let rowH = 34.0
        p.scroll(in: body, contentHeight: Double(networks.count) * rowH, &scroll) { offset in
            for (i, n) in networks.enumerated() {
                let line = Rect(x: body.x, y: body.y + Double(i) * rowH - offset, w: body.w - 6, h: rowH - 2)
                guard line.maxY > body.y, line.y < body.maxY else { continue }
                if n.connected { p.fill(line, p.veil(0.10), radius: 16) }
                let (icon, rest) = line.inset(dx: 11, dy: 0).cutLeft(22)
                let bars = ControlsLogic.bars(n.signal)
                p.symbol("wifi", in: icon, size: 13, color: n.connected ? p.accent : bars == 3 ? p.text : p.subtext.alpha(bars == 2 ? 1 : 0.6), weight: .medium)
                let words = n.connected ? (n.secured ? tr("Connected, secured") : tr("Connected")) : (n.secured ? tr("Secured") : tr("Open network"))
                let ww = min(rest.w * 0.62, p.measure(words, size: 11.5).w + 4)
                let (state, name) = rest.cutRight(ww)
                p.text(n.name, in: name.cutLeft(6).1.cutRight(6).1, size: 13, weight: n.connected ? .semibold : .regular)
                p.text(words, in: state, size: 11.5, color: p.subtext, align: .right)
            }
        }
    }

    private func drawBluetooth(_ p: Painter, _ r: Rect) {
        let body = drawSide(p, r, tr("Bluetooth"), on: nil, more: tr("Bluetooth settings"))
        switch mayBluetooth {
        case .refused:
            p.quiet(tr("Condu may not see your Bluetooth devices"), tr("Allow it in System Settings, Privacy & Security, Bluetooth."),
                    [(tr("Open System Settings…"), Action("ctl.allowBluetooth"))], style: .accent, in: body)
            return
        case .unasked:
            p.quiet(tr("Answer macOS' question…"), tr("Your devices show here when Condu may use Bluetooth."), in: body)
            return
        case .allowed, .unknown: break
        }
        if state.bluetoothOn != true {
            p.quiet(state.bluetoothOn == nil ? tr("Bluetooth can't be asked on this Mac") : tr("Bluetooth is off"),
                    tr("It is switched on and off in System Settings."), in: body)
            return
        }
        if devices.isEmpty {
            p.quiet("", tr("No paired devices"), in: body)
            return
        }
        let rowH = 34.0
        p.scroll(in: body, contentHeight: Double(devices.count) * rowH, &scroll) { offset in
            for (i, d) in devices.enumerated() {
                let line = Rect(x: body.x, y: body.y + Double(i) * rowH - offset, w: body.w - 6, h: rowH - 2)
                guard line.maxY > body.y, line.y < body.maxY else { continue }
                if d.connected { p.fill(line, p.veil(0.10), radius: 16) }
                let working = busy.contains(d.id)
                let label = working ? tr("Working on it…") : (d.connected ? tr("Disconnect") : tr("Connect"))
                let (button, rest) = line.cutLeft(11).1.cutRight(4).1.cutRight(p.measure(label, size: 11, weight: .medium).w + 22)
                if working { p.text(label, in: button, size: 11, color: p.subtext, align: .centre) } else {
                    p.button(label, in: button.inset(dx: 0, dy: 4), Action("ctl.bt", d.id), size: 11)
                }
                let words = d.connected ? (d.battery.map { "\(tr("Connected")) · \($0)%" } ?? tr("Connected")) : tr("Paired")
                let ww = min(rest.w * 0.55, p.measure(words, size: 11.5, digits: true).w + 10)
                let (state, name) = rest.cutRight(ww)
                p.text(d.name, in: name.cutRight(6).1, size: 13, weight: d.connected ? .semibold : .regular)
                p.text(words, in: state.cutRight(8).1, size: 11.5, color: p.subtext, align: .right, digits: true)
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
            mayBluetooth = s.bluetooth.permission
            // (Not listened to before its list was used, nor while macOS hadn't allowed it.)
            let listened = tokens.contains { $0.0 == "bluetooth" }
            if !listened { watch() }
            read()
            // (macOS' question may have been answered meanwhile.)
            if mayBluetooth == .unasked { mayBluetooth = s.bluetooth.permission }
            // Also when the list was used long ago: macOS may have forgotten its permission, and `watch` or `read`
            // above then waited for the user's answer, so that nobody else has heard of it.
            if first || !listened { NotificationCenter.default.post(name: ControlsPanel.usedBluetooth, object: nil) }
            paceLists()
        case .dark:
            switchDark(!state.dark)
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

    /// The user's click: macOS may ask now, and its window waits for the answer. So does what then switches it.
    private func switchDark(_ want: Bool) {
        guard !asking else { return }
        asking = true
        let appearance = s.appearance, work = s.work
        work.run { [weak self] in
            let may = appearance.permission == .allowed || appearance.request() == .allowed, done = may && appearance.setDark(want)
            work.main {
                guard let self = self else { return }
                self.asking = false
                if done { self.state.dark = want } else {
                    self.say(tr("macOS didn't let Condu switch it. Allow System Events for Condu under Privacy & Security, Automation."))
                }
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
