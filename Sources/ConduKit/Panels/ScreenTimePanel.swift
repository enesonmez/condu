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

    private var nowMs: Int { Int(Now.uptimeMs) }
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
        let t = Timer(timeInterval: ScreenTime.every, repeats: true) { [weak self] _ in self?.look() }
        t.tolerance = 3
        RunLoop.main.add(t, forMode: .common)
        timer = t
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
        if clearArmed != nil {
            if clearAsked { p.requestFrame() } else { clearArmed = nil }
        }
        let (left, rest) = r.cutLeft(min(206, r.w * 0.44))
        let (head, afterHead) = left.cutTop(26)
        drawHead(p, head, today)
        let (total, bars) = afterHead.cutTop(8).1.cutTop(54)
        drawTotal(p, total.inset(dx: 2, dy: 0), today)
        drawDays(p, bars.cutTop(4).1, today)
        drawApps(p, rest.cutLeft(18).1, today)
    }

    private func drawHead(_ p: Painter, _ r: Rect, _ today: Int) {
        var x = r.x
        let pills: [(String, String, Bool)] = [(tr("Today"), "time.today", shown == .today || shown == .day(today)), (tr("7 days"), "time.week", shown == .week)]
        for (label, action, on) in pills {
            let w = p.measure(label, size: 12, weight: .semibold).w + 24
            let pill = Rect(x: x, y: r.y, w: w, h: r.h)
            if on { p.fill(pill, p.veil(0.12), radius: r.h / 2) }
            p.hit(pill, Action(action), radius: r.h / 2)
            p.text(label, in: pill, size: 12, weight: .semibold, color: on ? p.text : p.subtext, align: .centre)
            x += w + 4
        }
        if clearAsked {
            let label = tr("Clear?")
            let w = max(66, p.measure(label, size: 12, weight: .semibold).w + 20)
            let pill = Rect(x: r.maxX - w, y: r.y, w: w, h: r.h)
            p.fill(pill, Painter.red.alpha(0.2), radius: r.h / 2)
            p.hit(pill, Action("time.clear"), radius: r.h / 2)
            p.text(label, in: pill, size: 12, weight: .semibold, color: Painter.red, align: .centre)
        } else {
            p.iconButton("trash", in: Rect(x: r.maxX - 26, y: r.y, w: 26, h: r.h), Action("time.clear"), size: 11, color: p.subtext)
        }
    }

    private func drawTotal(_ p: Painter, _ r: Rect, _ today: Int) {
        let total = counter.log.total(range(today))
        let (big, small) = r.cutTop(34)
        p.text(ScreenTime.timeText(total), in: big, size: 25, weight: .semibold, digits: true)
        let about: String
        switch shown {
        case .week: about = trf("{} a day", ScreenTime.timeText(total / max(1, counter.log.usedDays(ScreenTime.week(today)))))
        case .today:
            let d = Day(number: today)
            about = "\(DateText.weekdayLong(d.weekday)) \(DateText.dayMonth(d))"
        case .day(let n):
            let d = Day(number: n)
            about = "\(DateText.weekdayLong(d.weekday)), \(DateText.dayName(d, today: Day(number: today)).lowercased())"
        }
        p.text(about, in: small.cutTop(18).0, size: 12, color: p.subtext)
    }

    /// The last days as bars; a click shows one's apps.
    private func drawDays(_ p: Painter, _ r: Rect, _ today: Int) {
        let days = ScreenTime.week(today).map { ($0, counter.log.total($0...$0)) }
        let most = Double(max(1, days.map { $0.1 }.max() ?? 1))
        let labelH = 16.0, barW = 18.0
        let room = r.h - labelH - 4
        let on = range(today)
        for (i, cell) in r.columns(ScreenTime.days).enumerated() {
            let (day, ms) = days[i]
            let lit = on.contains(day)
            let h = max(3, Double(ms) / most * room)
            p.hit(cell, Action("time.day", String(day)), radius: 6)
            p.fill(Rect(x: cell.midX - barW / 2, y: r.y + room - h, w: barW, h: h), ms == 0 ? p.veil(0.11) : (lit ? p.accent : p.veil(0.25)),
                   radius: min(barW / 3, h / 2))
            p.text(String(DateText.weekdayShort(Day(number: day).weekday).prefix(3)), in: Rect(x: cell.x, y: r.maxY - labelH, w: cell.w, h: labelH),
                   size: 10.5, weight: lit ? .semibold : .regular, color: lit ? p.text : p.subtext, align: .centre)
        }
    }

    private func drawApps(_ p: Painter, _ r: Rect, _ today: Int) {
        let apps = Array(counter.log.apps(range(today)).prefix(ScreenTime.most))
        guard let most = apps.first.map({ Double(max(1, $0.front)) }) else {
            p.empty("hourglass", tr("Nothing counted here yet"), tr("It stays on your Mac. Off in Settings, Tabs."), in: r)
            return
        }
        let rowH = 36.0, icon = 20.0
        let anyBehind = apps.contains { $0.behind >= ScreenTime.minute }
        p.scroll(in: r, contentHeight: Double(apps.count) * rowH, &scroll) { offset in
            for (i, use) in apps.enumerated() {
                let row = Rect(x: r.x, y: r.y + Double(i) * rowH - offset, w: r.w - 6, h: rowH)
                guard row.maxY > r.y, row.y < r.maxY else { continue }
                let spot = Rect(x: row.x, y: row.midY - icon / 2 - 1, w: icon, h: icon)
                if let image = icons[use.name] { p.image(image, in: spot, fit: true) } else {
                    p.symbol(["app.fill", "app"], in: spot, size: 14, color: p.subtext)
                }
                let x = row.x + icon + 10
                let words = ScreenTime.timeText(use.front)
                let tw = p.measure(words, size: 12, digits: true).w + 2
                let line = Rect(x: x, y: row.y + 3, w: row.maxX - x, h: 18)
                p.text(use.name, in: Rect(x: line.x, y: line.y, w: line.w - tw - 8, h: line.h), size: 12.5)
                p.text(words, in: Rect(x: line.maxX - tw, y: line.y, w: tw, h: line.h), size: 12, color: p.subtext, align: .right, digits: true)
                let behindW = min(138.0, line.w * 0.55)
                if use.behind >= ScreenTime.minute {
                    p.text(trf("+{} background", ScreenTime.timeText(use.behind)), in: Rect(x: line.maxX - behindW, y: row.y + 19, w: behindW, h: 14),
                           size: 10.5, color: p.subtext, align: .right, digits: true)
                }
                p.progress(in: Rect(x: x, y: row.y + 25, w: anyBehind ? line.w - behindW - 8 : line.w, h: 3), value: Double(use.front) / most)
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
