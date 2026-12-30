// The Widgets tab: tiles side by side: the weather (once a place is typed),
// the drives and how full they are, and a timer. The timer goes on while the
// island is closed, which then shows the time that is left.

import AppKit
import ConduCore

final class WidgetsPanel: Panel {
    private var countdown = Countdown()
    private var loaded = false
    private var second: Timer?
    /// Nil until they were read once.
    private var drives: [VolumeInfo]?
    private var open = false
    /// They are being read; and whether that was asked for again meanwhile.
    private var reading = false, again = false
    private var observers: [NSObjectProtocol] = []
    private var kept: Kept<Countdown> { Kept("timer.json", gate: host.gate) }
    let weather: WeatherTile

    init(host: PanelHost) {
        weather = WeatherTile(host: host)
        super.init(id: .widgets, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        countdown = kept.load(Countdown())
    }

    // MARK: The timer runs with the island closed too

    override func start() {
        load()
        weather.start()
        observers = [NotificationCenter.default.addObserver(forName: ControlServer.clockMoved, object: nil, queue: .main) { [weak self] _ in
            self?.tick()
        }]
        tick()
    }

    override func stop() {
        second?.invalidate()
        second = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
    }

    private func tick() {
        if countdown.tick(now: DateText.nowMs) {
            kept.save(countdown)
            host.services.chime.play("Glass")
            host.show(Popup(kind: .message, symbols: ["timer", "clock"], title: tr("Time is up"),
                            body: trf("Your {} timer has ended.", Countdown.text(ms: countdown.totalMs)),
                            action: Action("tab", PanelID.widgets.rawValue), canWait: true, key: "timer"))
            host.liveChanged()
        }
        pace()
        host.redraw()
    }

    /// A tick a second while it runs, none otherwise.
    private func pace() {
        let running = countdown.state == .running
        if running, second == nil {
            second = Timer.main(1, repeats: true, tolerance: 0.1) { [weak self] _ in self?.tick() }
        } else if !running, let t = second {
            t.invalidate()
            second = nil
        }
    }

    override var isLive: Bool { countdown.state == .running }

    override func drawClosed(_ p: Painter, _ layout: IslandLayout) -> Bool {
        guard countdown.state == .running else { return false }
        let left = Countdown.text(ms: countdown.left(now: DateText.nowMs))
        p.edge(1 - Double(countdown.left(now: DateText.nowMs)) / Double(max(1, countdown.totalMs)))
        /// Smaller where it would be cut: above an hour it is longer than the room beside a notch.
        func time(_ room: Rect, _ most: Double) {
            var size = most
            while size > 6, p.measure(left, size: size, weight: .semibold, digits: true).w > room.w { size -= 0.5 }
            p.text(left, in: room, size: size, weight: .semibold, align: .centre, digits: true)
        }
        if layout.leftEar.w > 0, layout.rightEar.w > 0 {
            p.symbol(["timer", "clock"], in: layout.leftEar, size: 13, color: p.accent)
            time(layout.rightEar.inset(dx: 1, dy: 0), 11.5)
        } else {
            let body = layout.body.inset(dx: 10, dy: 0)
            let (icon, rest) = body.cutLeft(22)
            p.symbol(["timer", "clock"], in: icon, size: 13, color: p.accent)
            time(rest, 12)
        }
        return true
    }

    override func opened() {
        load()
        open = true
        readDrives()
        weather.opened()
        host.services.volumes.watch { [weak self] in self?.readDrives() }
    }

    override func closed() {
        host.services.volumes.unwatch()
        open = false
        weather.closed()
    }

    /// In the background: one that is out of reach (on the network) can hold the answer up for long, so one reading at a time.
    private func readDrives() {
        again = reading
        guard !reading else { return }
        reading = true
        let volumes = host.services.volumes, work = host.services.work
        work.run { [weak self] in
            let found = volumes.volumes()
            work.main {
                guard let self = self else { return }
                self.reading = false
                guard self.open else { return }
                self.drives = found
                self.host.redraw()
                if self.again { self.readDrives() }
            }
        }
    }

    // MARK: Drawing

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        let gap = 8.0
        // The weather has the most to say; the timer needs room for its ring.
        let room = r.w - 2 * gap
        let (first, rest) = r.cutLeft((room * 0.40).rounded())
        let (second, third) = rest.cutLeft(gap).1.cutLeft((room * 0.26).rounded())
        p.card(first)
        weather.draw(p, first.inset(dx: 10, dy: 8))
        drawDrives(p, second)
        drawTimer(p, third.cutLeft(gap).1)
    }

    private func drawDrives(_ p: Painter, _ r: Rect) {
        p.card(r)
        let inner = r.inset(dx: 10, dy: 8)
        let (head, list) = inner.cutTop(18)
        p.heading(tr("Drives"), in: head)
        guard let drives = drives else { return }
        guard !drives.isEmpty else {
            p.text(tr("No drives found"), in: list.cutTop(24).0, size: 11.5, color: p.subtext)
            return
        }
        let rowH = 44.0
        p.scroll(in: list, contentHeight: Double(drives.count) * rowH, &scroll) { offset in
            var y = list.y - offset + 2
            for (i, d) in drives.enumerated() {
                let row = Rect(x: list.x, y: y, w: list.w - 4, h: rowH - 4)
                y += rowH
                p.hit(row, Action("drive.open", String(i)), radius: 8)
                var words = row.inset(dx: 4, dy: 3)
                if d.ejectable {
                    let (eject, rest) = words.cutRight(22)
                    p.iconButton("eject.fill", in: eject.centred(w: 20, h: 20), Action("drive.eject", String(i)), size: 9, color: p.subtext)
                    words = rest
                }
                let (nameR, below) = words.cutTop(16)
                p.text(d.name, in: nameR, size: 12, weight: .medium)
                let (barR, sizeR) = below.cutTop(9)
                p.progress(in: Rect(x: barR.x, y: barR.midY - 2, w: barR.w, h: 4), value: d.used,
                           color: d.used > 0.9 ? Painter.red : (d.used > 0.75 ? Painter.orange : nil))
                // In a narrow tile only what is left.
                let whole = trf("{} free of {}", DateText.bytes(d.free), DateText.bytes(d.total))
                let fits = p.measure(whole, size: 10, digits: true).w <= sizeR.w
                p.text(fits ? whole : trf("{} free", DateText.bytes(d.free)), in: sizeR, size: 10, color: p.subtext, digits: true)
            }
        }
    }

    static let presets = [5, 15, 25, 45]

    private func drawTimer(_ p: Painter, _ r: Rect) {
        p.card(r)
        let inner = r.inset(dx: 10, dy: 8)
        let (head, afterHead) = inner.cutTop(18)
        p.heading(tr("Timer"), in: head)
        let now = DateText.nowMs
        let (buttons, upper) = afterHead.cutBottom(28)
        let still = countdown.state == .idle || countdown.state == .ended
        let (chips, ringArea) = still ? upper.cutBottom(28) : (Rect.zero, upper)

        // The ring and the time in it.
        // Beside the ring there is room for the less and more buttons.
        let radius = max(20, min((ringArea.w - 56) / 2, ringArea.h / 2 - 6))
        p.ring(ringArea.midX, ringArea.midY, radius, value: 1, p.veil(0.12), width: 5)
        if countdown.state != .idle {
            p.ring(ringArea.midX, ringArea.midY, radius, value: countdown.progress(now: now),
                   countdown.state == .ended ? Painter.green : p.accent, width: 5)
        }
        let text = countdown.state == .ended ? tr("Done") : Countdown.text(ms: countdown.left(now: now))
        p.text(text, in: ringArea.centred(w: radius * 2 - 14, h: 24), size: radius > 34 ? 19 : 15, weight: .semibold, align: .centre, digits: true)
        if still {
            p.iconButton("minus", in: Rect(x: ringArea.x, y: ringArea.midY - 12, w: 24, h: 24), Action("timer.less"), size: 10)
            p.iconButton("plus", in: Rect(x: ringArea.maxX - 24, y: ringArea.midY - 12, w: 24, h: 24), Action("timer.more"), size: 10)
            let cells = chips.inset(dx: 0, dy: 2).columns(WidgetsPanel.presets.count, gap: 4)
            for (i, m) in WidgetsPanel.presets.enumerated() {
                let on = countdown.totalMs == m * 60_000
                p.fill(cells[i], on ? p.accent : p.veil(0.08), radius: cells[i].h / 2)
                p.hit(cells[i], Action("timer.set", String(m)), radius: cells[i].h / 2)
                p.text("\(m)", in: cells[i], size: 11, weight: .medium, color: on ? p.onAccent : p.text, align: .centre, digits: true)
            }
        }
        switch countdown.state {
        case .idle, .ended:
            p.button(tr("Start"), in: buttons.inset(dx: 0, dy: 1), Action("timer.start"), style: .accent, symbol: "play.fill")
        case .running, .paused:
            let row = buttons.inset(dx: 0, dy: 1)
            func wide(_ word: String) -> Double { p.measure(word, size: 11.5, weight: .medium).w + 17 }
            // The words where both fit, in whatever language; else the signs alone. (The first button has a sign as well.)
            let reset = wide(tr("Reset")), wordy = max(wide(tr("Pause")), wide(tr("Go on"))) + 20 + 6 + reset <= row.w
            let (first, rest) = row.cutLeft(wordy ? row.w - 6 - reset : (row.w - 6) / 2)
            let second = rest.cutLeft(6).1
            if countdown.state == .running {
                p.button(wordy ? tr("Pause") : "", in: first, Action("timer.pause"), symbol: "pause.fill", size: 11.5)
            } else {
                p.button(wordy ? tr("Go on") : "", in: first, Action("timer.start"), style: .accent, symbol: "play.fill", size: 11.5)
            }
            if wordy { p.button(tr("Reset"), in: second, Action("timer.reset"), size: 11.5) } else {
                p.button("", in: second, Action("timer.reset"), symbol: "arrow.counterclockwise", size: 11.5)
            }
        }
    }

    // MARK: What happens

    private func drive(_ action: Action) -> VolumeInfo? {
        guard let i = Int(action.arg), let drives = drives, drives.indices.contains(i) else { return nil }
        return drives[i]
    }

    override func act(_ action: Action) {
        if action.id.hasPrefix("weather.") {
            weather.act(action)
            host.redraw()
            return
        }
        let now = DateText.nowMs
        let wasLive = isLive
        switch action.id {
        case "timer.start": countdown.start(now: now)
        case "timer.pause": countdown.pause(now: now)
        case "timer.reset": countdown.reset()
        case "timer.less": countdown.set(ms: countdown.totalMs - 60_000)
        case "timer.more": countdown.set(ms: countdown.totalMs + 60_000)
        case "timer.set": countdown.set(ms: (Int(action.arg) ?? 5) * 60_000)
        case "drive.open":
            guard let d = drive(action) else { return }
            host.open(URL(fileURLWithPath: d.path))
            host.collapse()
            return
        case "drive.eject":
            guard let d = drive(action) else { return }
            host.services.volumes.eject(d.path) { [weak self] ok in
                guard let self = self else { return }
                self.readDrives()
                if !ok {
                    self.host.show(Popup(kind: .message, symbols: ["eject"], title: trf("{} is in use", d.name),
                                         body: tr("Close what is open on it and try again."), key: "eject"))
                }
            }
            return
        default: return
        }
        kept.save(countdown)
        pace()
        if isLive != wasLive { host.liveChanged() }
        host.redraw()
    }

    override func fieldChanged(_ id: String, _ text: String) {
        weather.fieldChanged(id, text)
    }

    override func fieldCommitted(_ id: String, _ text: String) {
        weather.fieldCommitted(id, text)
    }

    override func configChanged() {
        weather.configChanged()
    }

    override func key(_ key: Key) -> Bool {
        weather.key(key)
    }

    override var holdsOpen: Bool { weather.holdsOpen }

    override func debugState() -> [String: Any] {
        load()
        return ["timer": countdown.state.rawValue, "leftMs": countdown.left(now: DateText.nowMs), "totalMs": countdown.totalMs,
                "drives": drives?.count ?? 0, "weather": weather.debugState()]
    }
}
