// The Screen time tab: how long each app was in front today, on a day or
// over the last seven days, and how long it ran behind the others. Counted
// from the start while the tab is switched on, open or not; kept in
// screentime.json for 14 days. Names of apps and minutes only.

import AppKit
import ConduCore

final class ScreenTimePanel: Panel {
    private enum Shown: Equatable {
        case today
        case day(Int)
        case week
    }

    private var counter = ScreenCounter()
    private var loaded = false
    private var timer: Timer?
    private var savedAtMs = 0
    private var shown = Shown.today
    /// When the bin was clicked first (ms); the second click forgets everything.
    private var clearArmed: Int?
    private var icons: [String: NSImage] = [:]
    private var observer: NSObjectProtocol?
    private var kept: Kept<ScreenLog> { Kept("screentime.json", gate: host.gate) }
    private var usage: UsageSource { host.services.usage }

    init(host: PanelHost) {
        super.init(id: .screentime, host: host)
    }

    private var today: Int { WallClock.today().number }

    private func load() {
        guard !loaded else { return }
        loaded = true
        counter = ScreenCounter(kept.load(ScreenLog()))
    }

    // MARK: Counting, with the island closed too

    override func start() {
        load()
        usage.watch { [weak self] event in
            guard let self = self else { return }
            switch event {
            case .front: self.look()
            case .away:
                self.look()
                self.counter.pause()
                self.pace(false)
                self.save()
            case .back:
                self.counter.pause()
                self.pace(true)
                self.look()
            }
        }
        observer = NotificationCenter.default.addObserver(forName: ControlServer.clockMoved, object: nil, queue: .main) { [weak self] _ in
            self?.look()
        }
        pace(true)
        look()
    }

    override func stop() {
        look()
        save()
        usage.unwatch()
        pace(false)
        if let o = observer { NotificationCenter.default.removeObserver(o) }
        observer = nil
    }

    /// A look every quarter of a minute while the screen is on; none while it is off.
    private func pace(_ on: Bool) {
        timer?.invalidate()
        timer = nil
        guard on else { return }
        timer = Timer.main(ScreenTime.every, repeats: true, tolerance: 3) { [weak self] _ in self?.look() }
    }

    private func look() {
        let u = usage
        counter.look(nowMs: nowMs, today: today, front: u.front(), running: counter.wantsRunning ? u.running() : nil, idleMs: u.idleMs,
                     playing: u.playing)
        if counter.dirty, nowMs - savedAtMs >= ScreenTime.saveMs { save() }
        if host.isOpen { host.redraw() }
    }

    private func save() {
        guard counter.dirty else { return }
        kept.save(counter.log)
        counter.dirty = false
        savedAtMs = nowMs
    }

    // MARK: The tab

    override func opened() {
        load()
        look()
        shown = .today
        scroll.jump(to: 0)
        readIcons()
    }

    override func closed() {
        clearArmed = nil
        icons = [:]
    }

    private func readIcons() {
        let files = host.services.files
        for use in counter.log.apps(ScreenTime.week(today)).prefix(ScreenTime.most) where icons[use.name] == nil {
            if let path = counter.log.path(of: use.name), !path.isEmpty, files.exists(path) { icons[use.name] = files.icon(path) }
        }
    }

    /// The days looked at.
    private func range(_ today: Int) -> ClosedRange<Int> {
        switch shown {
        case .today: return today...today
        case .day(let d): return d...d
        case .week: return ScreenTime.week(today)
        }
    }

    private var clearAsked: Bool {
        clearArmed.map { nowMs - $0 < ScreenTime.clearConfirmMs } ?? false
    }

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        let today = self.today
        if !clearAsked { clearArmed = nil }
        let wide = r.w >= 560
        let (left, rest) = r.cutLeft(wide ? 214 : 170)
        drawTotal(p, left, today)
        drawDays(p, left.cutBottom(118).0, today)
        let (head, apps) = rest.cutLeft(wide ? 28 : 16).1.cutTop(28)
        drawHead(p, head)
        drawApps(p, apps.cutTop(6).1, today, wide: wide)
    }

    private func drawHead(_ p: Painter, _ r: Rect) {
        if clearAsked {
            // Alone in the line: in some languages it is as long as the two beside it.
            let label = tr("Clear?"), w = p.measure(label, size: 12, weight: .medium).w + 28
            p.button(label, in: r.cutRight(w).0, Action("time.clear"), style: .accent)
            return
        }
        var x = r.x
        for (label, action, on) in [(tr("Today"), "time.today", shown == .today), (tr("7 days"), "time.week", shown == .week)] {
            let w = p.measure(label, size: 12, weight: .medium).w + 28
            p.button(label, in: Rect(x: x, y: r.y, w: w, h: r.h), Action(action), style: on ? .accent : .soft)
            x += w + 6
        }
        p.iconButton("trash", in: Rect(x: r.maxX - 26, y: r.y + 1, w: 26, h: 26), Action("time.clear"), size: 13, color: p.subtext)
    }

    private func drawTotal(_ p: Painter, _ r: Rect, _ today: Int) {
        let total = counter.log.total(range(today))
        let h = p.headline(ScreenTime.timeText(total), in: r, size: 32) + 2
        var about: String
        switch shown {
        case .week: about = trf("{} a day", ScreenTime.timeText(total / max(1, counter.log.usedDays(ScreenTime.week(today)))))
        case .today:
            about = DateText.weekdayDate(Day(number: today))
            let before = counter.log.total((today - 1)...(today - 1)), more = total - before
            if before >= ScreenTime.minute, abs(more) >= ScreenTime.minute {
                let time = ScreenTime.timeText(abs(more))
                about = more > 0 ? trf("{} more than yesterday", time) : trf("{} less than yesterday", time)
            }
        case .day(let n):
            let d = Day(number: n)
            about = n == today - 1 ? "\(DateText.weekdayLong(d.weekday)), \(tr("Yesterday").lowercased())" : DateText.weekdayDate(d)
        }
        p.text(about, in: r.cutTop(h).1.cutTop(32).0, size: 12.5, color: p.subtext, lines: 2, top: true)
    }

    /// The last days as bars; a click shows one's apps.
    private func drawDays(_ p: Painter, _ r: Rect, _ today: Int) {
        let days = ScreenTime.week(today).map { ($0, counter.log.total($0...$0)) }
        let most = Double(max(1, days.map { $0.1 }.max() ?? 1))
        let labelH = 16.0, room = r.h - labelH - 5
        let on = range(today), names = days.map { DateText.weekdayHead(Day(number: $0.0).weekday) }
        let size = names.map { p.size(of: $0, upTo: 11, in: r.w / Double(ScreenTime.days) - 1, weight: .semibold) }.min() ?? 11
        for (i, cell) in r.columns(ScreenTime.days, gap: 0).enumerated() {
            let (day, ms) = days[i]
            let lit = on.contains(day)
            let h = max(3, Double(ms) / most * room), bar = cell.inset(dx: 4, dy: 0)
            p.hit(cell, Action("time.day", String(day)), radius: 10)
            p.fill(Rect(x: bar.x, y: r.y + room - h, w: bar.w, h: h), ms == 0 ? p.veil(0.11) : (lit ? p.accent : p.veil(0.22)), radius: min(7, h / 2))
            p.text(names[i], in: Rect(x: cell.x, y: r.maxY - labelH, w: cell.w, h: labelH),
                   size: size, weight: .semibold, color: lit ? p.text : p.subtext, align: .centre)
        }
    }

    private func drawApps(_ p: Painter, _ r: Rect, _ today: Int, wide: Bool) {
        let apps = Array(counter.log.apps(range(today)).prefix(ScreenTime.most))
        guard let most = apps.first.map({ Double(max(1, $0.front)) }) else {
            p.quiet(tr("Nothing counted here yet"), tr("It stays on your Mac. Off in Settings, Tabs."), in: r)
            return
        }
        let rowH = 35.0, icon = 22.0
        p.scroll(in: r, contentHeight: Double(apps.count) * rowH, &scroll) { offset in
            for (i, use) in apps.enumerated() {
                let row = Rect(x: r.x, y: r.y + Double(i) * rowH - offset, w: r.w - 6, h: rowH)
                guard row.maxY > r.y, row.y < r.maxY else { continue }
                let spot = Rect(x: row.x, y: row.midY - icon / 2, w: icon, h: icon)
                if let image = icons[use.name] { p.image(image, in: spot, fit: true) } else {
                    p.symbol(["app.fill", "app"], in: spot, size: 15, color: p.subtext)
                }
                let (line, below) = row.cutLeft(icon + 10).1.inset(dx: 0, dy: 3).cutTop(18)
                let words = ScreenTime.timeText(use.front), tw = p.measure(words, size: 12.5, weight: .semibold, digits: true).w + 2
                p.text(words, in: line.cutRight(tw).0, size: 12.5, weight: .semibold, align: .right, digits: true)
                var name = line.cutRight(tw + 10).1, bar = Rect(x: line.x, y: below.y + 4, w: line.w, h: 4)
                if use.behind >= ScreenTime.minute {
                    // Beside the time, or beside the bar where the island is narrow.
                    let behind = trf("+{} background", ScreenTime.timeText(use.behind))
                    let size = p.size(of: behind, upTo: 11, in: line.w * 0.6 - 2, weight: .regular), bw = p.measure(behind, size: size, digits: true).w + 2
                    let (spot, rest) = (wide ? name : below).cutRight(bw)
                    p.text(behind, in: spot, size: size, color: p.subtext, align: .right, digits: true)
                    if wide { name = rest.cutRight(8).1 } else { bar.w = rest.w - 8 }
                }
                p.text(use.name, in: name, size: 13, weight: .medium)
                p.progress(in: bar, value: Double(use.front) / most)
            }
        }
    }

    // MARK: What happens

    override func act(_ action: Action) {
        scroll.jump(to: 0)
        switch action.id {
        case "time.today": shown = .today
        case "time.week": shown = .week
        case "time.day":
            guard let d = Int(action.arg) else { return }
            shown = d == today ? .today : .day(d)
        case "time.clear":
            if clearAsked {
                clearArmed = nil
                counter.clear()
                icons = [:]
                save()
            } else {
                clearArmed = nowMs
                redraw(after: ScreenTime.clearConfirmMs)
            }
        default: return
        }
        readIcons()
        host.redraw()
    }

    override func debugState() -> [String: Any] {
        load()
        let today = self.today
        let shownName: String
        switch shown {
        case .today: shownName = "today"
        case .week: shownName = "week"
        case .day(let d): shownName = "day \(today - d)"
        }
        return ["shown": shownName, "totalMs": counter.log.total(range(today)), "apps": counter.log.apps(range(today)).count,
                "weekMs": counter.log.total(ScreenTime.week(today)), "counting": timer != nil, "clearAsked": clearAsked]
    }

    /// A log as if counted, for pictures and tests.
    func pretend(_ log: ScreenLog) {
        loaded = true
        counter = ScreenCounter(log)
    }
}
