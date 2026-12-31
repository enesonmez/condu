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
            var popup = Popup(kind: .message, symbols: ["timer", "clock"], title: tr("Time is up"),
                              body: trf("Your {} timer has ended.", Countdown.text(ms: countdown.totalMs)),
                              action: Action("tab", PanelID.widgets.rawValue), canWait: true, key: "timer")
            popup.over = true
            host.show(popup)
            host.liveChanged()
        }
        pace()
        // (Not another tab that is in front.)
        if open || !host.isOpen { host.redraw() }
    }

    /// A tick a second while it runs, and only the one at its end while nobody sees it; none otherwise.
    private func pace() {
        let running = countdown.state == .running, every = running && !host.away
        if !running || second?.isValid != true || second?.timeInterval != (every ? 1 : 0) {
            second?.invalidate()
            second = nil
        }
        guard running, second == nil else { return }
        let tick: (Timer) -> Void = { [weak self] _ in self?.tick() }
        second = every ? Timer.main(1, repeats: true, tolerance: 0.1, tick)
            : Timer.main(Double(countdown.left(now: DateText.nowMs)) / 1000 + 0.05, repeats: false) { [weak self] _ in
                // (Let go first: should the clock have been set back a little, the rest is waited for anew.)
                self?.second = nil
                self?.tick()
            }
    }

    override func viewChanged() { tick() }

    override var isLive: Bool { countdown.state == .running }

    override func drawClosed(_ p: Painter, _ layout: IslandLayout) -> Bool {
        guard countdown.state == .running else { return false }
        let left = Countdown.text(ms: countdown.left(now: DateText.nowMs))
        p.edge(1 - Double(countdown.left(now: DateText.nowMs)) / Double(max(1, countdown.totalMs)))
        guard !layout.onlyEdge else { return true }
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
        let wide = r.w >= 560, gap = wide ? 30.0 : 16, room = r.w - 2 * gap
        let (first, rest) = r.cutLeft((room * 0.36).rounded())
        let (second, third) = rest.cutLeft(gap).1.cutLeft((room * 0.28).rounded())
        weather.draw(p, first)
        drawDrives(p, second)
        drawTimer(p, third.cutLeft(gap).1)
    }

    private func drawDrives(_ p: Painter, _ r: Rect) {
        guard let drives = drives else { return }
        guard !drives.isEmpty else {
            p.text(tr("No drives found"), in: r.cutTop(34).0, size: 12, color: p.subtext, lines: 2, top: true)
            return
        }
        let rowH = 52.0
        // (The highlight reaches a little past the words.)
        let list = Rect(x: r.x - 6, y: r.y, w: r.w + 12, h: r.h)
        p.scroll(in: list, contentHeight: Double(drives.count) * rowH, &scroll) { offset in
            for (i, d) in drives.enumerated() {
                let row = Rect(x: list.x, y: list.y + Double(i) * rowH - offset, w: list.w, h: rowH - 4)
                p.hit(row, Action("drive.open", String(i)), radius: 12)
                let words = Rect(x: r.x, y: row.y + 2, w: r.w, h: row.h - 4)
                var (nameR, below) = words.cutTop(18)
                if d.ejectable {
                    let (eject, rest) = nameR.cutRight(22)
                    p.iconButton("eject.fill", in: eject.centred(w: 20, h: 20), Action("drive.eject", String(i)), size: 9, color: p.subtext,
                                 says: tr("Eject the disk"))
                    nameR = rest
                }
                p.text(d.name, in: nameR, size: 13, weight: .semibold)
                let (barR, sizeR) = below.cutTop(11)
                p.progress(in: Rect(x: barR.x, y: barR.midY - 2.5, w: barR.w, h: 5), value: d.used, color: d.used > 0.9 ? Painter.orange : nil)
                // In a narrow island only what is left.
                let whole = trf("{} free of {}", DateText.bytes(d.free), DateText.bytes(d.total))
                let fits = p.measure(whole, size: 11, digits: true).w <= sizeR.w
                p.text(fits ? whole : trf("{} free", DateText.bytes(d.free)), in: sizeR, size: 11, color: p.subtext, digits: true)
            }
        }
    }

    static let presets = [5, 15, 25, 45]

    private func drawTimer(_ p: Painter, _ r: Rect) {
        let now = DateText.nowMs, state = countdown.state
        let (foot, top) = r.cutBottom(30)
        let number = Rect(x: r.x, y: r.y + 4, w: r.w, h: 44)
        if state == .ended {
            p.edge(1, color: Painter.orange)
            let h = p.headline(tr("Time is up"), in: top, size: 34, color: Painter.orange) + 4
            p.text(trf("Your {} timer has ended.", Countdown.text(ms: countdown.totalMs)), in: top.cutTop(h).1.cutTop(50).0, size: 12.5, lines: 3, top: true)
            let cells = foot.columns(2, gap: 6)
            let more = tr("5 more min")
            p.button(more, in: cells[0], Action("timer.again"), size: p.size(of: more, upTo: 12, in: cells[0].w - 17))
            p.button(tr("OK"), in: cells[1], Action("timer.reset"), style: .accent)
            return
        }
        let h = p.figure(Countdown.text(ms: countdown.left(now: now)), in: number, size: 60, color: state == .running ? p.accent : nil, digits: true)
        if state == .idle {
            let cells = top.cutBottom(8).1.cutBottom(28).0.columns(WidgetsPanel.presets.count, gap: 6)
            for (i, m) in WidgetsPanel.presets.enumerated() {
                p.button("\(m)", in: cells[i], Action("timer.set", String(m)), style: countdown.totalMs == m * 60_000 ? .accent : .soft)
            }
            for (sign, id, x) in [("minus", "timer.less", foot.x), ("plus", "timer.more", foot.maxX - 30)] {
                let round = Rect(x: x, y: foot.y, w: 30, h: 30)
                p.fill(round, p.veil(0.10), radius: 15)
                p.iconButton(sign, in: round, Action(id), size: 11)
            }
            p.button(tr("Start"), in: foot.inset(dx: 36, dy: 0), Action("timer.start"), style: .accent)
            return
        }
        p.edge(countdown.progress(now: now))
        p.text(state == .paused ? tr("Paused") : trf("left of {} min", countdown.totalMs / 60_000), in: Rect(x: r.x, y: number.y + h + 8, w: r.w, h: 18), size: 13, color: p.subtext)
        // The words where both fit, in whatever language; else the signs alone.
        let cells = foot.columns(2, gap: 6)
        let wordy = ["Pause", "Go on", "Reset"].allSatisfy { p.measure(tr($0), size: 12, weight: .medium).w + 17 <= cells[0].w }
        let sign: (Bool, String) -> String? = { $0 ? nil : $1 }
        if state == .running {
            p.button(wordy ? tr("Pause") : "", in: cells[0], Action("timer.pause"), symbol: sign(wordy, "pause.fill"))
        } else {
            p.button(wordy ? tr("Go on") : "", in: cells[0], Action("timer.start"), style: .accent, symbol: sign(wordy, "play.fill"))
        }
        p.button(wordy ? tr("Reset") : "", in: cells[1], Action("timer.reset"), symbol: sign(wordy, "arrow.counterclockwise"))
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
        case "timer.again":
            countdown.set(ms: 5 * 60_000)
            countdown.start(now: now)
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
        return ["timer": countdown.state.rawValue, "leftMs": countdown.left(now: DateText.nowMs), "totalMs": countdown.totalMs, "every": second?.timeInterval ?? -1,
                "drives": drives?.count ?? 0, "weather": weather.debugState()]
    }
}
