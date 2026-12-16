// The Calendar tab: the picked day and its reminders at the left, its month
// at the right. "call mum 6pm" written into the line becomes a reminder, and
// the island says it when its time comes, open or closed. Kept in reminders.json.

import AppKit
import ConduCore

/// Something on a day that is not a reminder of Condu's own: an event of a
/// calendar the user follows.
public struct DayEntry: Equatable {
    public var title: String
    /// Minutes of local time since 1970; nil for a whole day.
    public var at: Int?
    public var end: Int?
    public var calendar: String

    public init(title: String, at: Int?, end: Int? = nil, calendar: String = "") {
        self.title = title
        self.at = at
        self.end = end
        self.calendar = calendar
    }
}

final class CalendarPanel: Panel {
    private var reminders = ReminderList(now: 0)
    private var loaded = false
    private var picked = WallClock.today()
    private var shown = Month(of: WallClock.today())
    private var draft = ""
    /// Why the last line written made no reminder.
    private var problem = ""
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var kept: Kept<[Reminder]> { Kept("reminders.json", gate: host.gate) }
    /// Events of followed calendars on a day, and the days of a month that have some.
    var entries: (Day) -> [DayEntry] = { _ in [] }
    var entryDays: (Month) -> Set<Int> = { _ in [] }
    /// Called when the tab is opened, so followed calendars can be read again.
    var onOpen: () -> Void = {}

    init(host: PanelHost) {
        super.init(id: .calendar, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        reminders = ReminderList(kept.load([]), now: WallClock.minutes())
    }

    private func save() {
        kept.save(reminders.list)
    }

    // MARK: Saying reminders, also while the island is closed

    override func start() {
        load()
        let look: (Notification) -> Void = { [weak self] _ in self?.check() }
        let nc = NotificationCenter.default
        observers = [
            nc.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main, using: look),
            nc.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: look),
            nc.addObserver(forName: ControlServer.clockMoved, object: nil, queue: .main, using: look),
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: look),
        ]
        check()
    }

    override func stop() {
        timer?.invalidate()
        timer = nil
        for o in observers {
            NotificationCenter.default.removeObserver(o)
            NSWorkspace.shared.notificationCenter.removeObserver(o)
        }
        observers = []
    }

    /// Says what is due, and waits for the next one: only for that, however far off it is.
    private func check() {
        let now = WallClock.minutes()
        let due = reminders.takeDue(now: now)
        if !due.isEmpty {
            save()
            for r in due {
                host.show(Popup(kind: .message, symbols: ["bell.fill", "bell"], title: r.what, body: reminderBody(r, now: now),
                                action: Action("tab", PanelID.calendar.rawValue), canWait: true, key: "reminder.\(r.at).\(r.what)"))
            }
            if host.isOpen { host.redraw() } else { host.liveChanged() }
        }
        arm()
    }

    private func reminderBody(_ r: Reminder, now: Int) -> String {
        now - r.at <= 1 ? DateText.time(r.at) : trf("Was due {}", DateText.due(r.at, now: now))
    }

    private func arm() {
        timer?.invalidate()
        timer = nil
        guard let next = reminders.next else { return }
        let wait = WallClock.date(minutes: next.at).timeIntervalSince(Now.date)
        let t = Timer(timeInterval: max(0.2, wait + 0.05), repeats: false) { [weak self] _ in self?.check() }
        t.tolerance = wait > 120 ? 1 : 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    override var badge: Int { reminders.unseen }

    override func opened() {
        load()
        picked = WallClock.today()
        shown = Month(of: picked)
        draft = ""
        problem = ""
        if reminders.see() { save() }
        onOpen()
    }

    // MARK: Drawing

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        let now = WallClock.minutes(), today = WallClock.day(of: now)
        let monthW = min(270.0, r.w * 0.54)
        let (rest, left) = r.cutRight(monthW)
        drawDay(p, left.cutRight(12).1, now: now, today: today)
        drawMonth(p, rest, today: today)
    }

    private func drawDay(_ p: Painter, _ r: Rect, now: Int, today: Day) {
        let (head, afterHead) = r.cutTop(34)
        let (title, sub) = head.cutTop(19)
        p.text("\(DateText.weekdayLong(picked.weekday)), \(DateText.dayMonth(picked))", in: title.inset(dx: 2, dy: 0), size: 13.5,
               weight: .semibold)
        let away = picked.number - today.number
        let subText: String
        switch away {
        case 0: subText = tr("Today")
        case 1: subText = tr("Tomorrow")
        case -1: subText = tr("Yesterday")
        default: subText = away > 0 ? trf("In {} days", away) : trf("{} days ago", -away)
        }
        p.text(subText, in: sub.inset(dx: 2, dy: 0), size: 11, color: away == 0 ? p.accent : p.subtext)

        let (line, afterLine) = afterHead.cutTop(4).1.cutTop(30)
        p.card(line, radius: 10)
        let (addArea, fieldArea) = line.inset(dx: 6, dy: 4).cutRight(22)
        p.iconButton("plus", in: addArea, Action("cal.add"), active: !draft.trimmingCharacters(in: .whitespaces).isEmpty, size: 10)
        p.field("cal.new", in: fieldArea.inset(dx: 6, dy: 3), text: draft, placeholder: tr("call mum 6pm"))

        var list = afterLine.cutTop(6).1
        if !problem.isEmpty {
            let (note, below) = list.cutTop(28)
            p.text(problem, in: note.inset(dx: 4, dy: 0), size: 10.5, color: Painter.orange, lines: 2)
            list = below
        }
        let mine = reminders.on(picked)
        let others = entries(picked).sorted { ($0.at ?? Int.min) < ($1.at ?? Int.min) }
        if mine.isEmpty, others.isEmpty {
            p.text(tr("Nothing on this day"), in: list.cutTop(24).0.inset(dx: 4, dy: 0), size: 11.5, color: p.subtext)
            return
        }
        let rowH = 26.0
        p.scroll(in: list, contentHeight: Double(mine.count + others.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for (i, rem) in mine.enumerated() {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH)
                y += rowH
                let (timeR, restR) = row.inset(dx: 4, dy: 0).cutLeft(DateText.twelveHour ? 58 : 40)
                p.text(DateText.time(rem.at), in: timeR, size: 11, weight: .medium, color: rem.said ? p.subtext : p.accent, digits: true)
                let (del, words) = restR.cutRight(22)
                if rem.said { p.struck(rem.what, in: words.cutRight(4).1, size: 12, color: p.subtext) } else {
                    p.text(rem.what, in: words.cutRight(4).1, size: 12)
                }
                p.iconButton("xmark", in: del.centred(w: 20, h: 20), Action("cal.delete", String(i)), size: 8, color: p.subtext.alpha(0.8))
            }
            for e in others {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH)
                y += rowH
                let (timeR, words) = row.inset(dx: 4, dy: 0).cutLeft(DateText.twelveHour ? 58 : 40)
                p.text(e.at.map(DateText.time) ?? tr("All day"), in: timeR, size: e.at == nil ? 9.5 : 11, weight: .medium, color: p.subtext,
                       digits: true)
                p.fill(Rect(x: words.x, y: row.midY - 6, w: 2.5, h: 12), p.accent.alpha(0.7), radius: 1.2)
                p.text(e.title, in: words.cutLeft(8).1, size: 12)
            }
        }
    }

    private func drawMonth(_ p: Painter, _ r: Rect, today: Day) {
        p.card(r)
        let inner = r.inset(dx: 8, dy: 6)
        let (head, afterHead) = inner.cutTop(24)
        p.text("\(DateText.monthName(shown.month)) \(shown.year)", in: head.inset(dx: 4, dy: 0), size: 12.5, weight: .semibold)
        let next = Rect(x: head.maxX - 22, y: head.y + 1, w: 22, h: 22)
        let prev = next.offset(dx: -24, dy: 0)
        p.iconButton("chevron.right", in: next, Action("cal.next"), size: 9.5)
        p.iconButton("chevron.left", in: prev, Action("cal.prev"), size: 9.5)
        if shown != Month(of: today) || picked != today {
            let label = tr("Today")
            let w = p.measure(label, size: 10.5, weight: .medium).w + 16
            p.button(label, in: Rect(x: prev.x - w - 4, y: head.y + 2, w: w, h: 20), Action("cal.today"), size: 10.5)
        }
        let first = DateText.firstWeekday(host.config.calendar.firstWeekday)
        let (names, grid) = afterHead.cutTop(16)
        for (i, cell) in names.columns(7).enumerated() {
            let wd = (first + i) % 7
            p.text(String(DateText.weekdayShort(wd).prefix(2)), in: cell, size: 9.5, weight: .medium, color: p.subtext.alpha(wd >= 5 ? 0.6 : 1),
                   align: .centre)
        }
        let days = shown.grid(firstWeekday: first)
        let marked = reminders.days(in: shown).union(entryDays(shown))
        // The sixth week is often all next month's: without it the rows are taller.
        let weeks = days[35].month == shown.month ? 6 : 5
        for (w, rowR) in grid.rows(weeks).enumerated() {
            for (d, cell) in rowR.columns(7).enumerated() {
                let day = days[w * 7 + d]
                let inMonth = day.month == shown.month
                let size = min(cell.w, cell.h) - 2
                let spot = cell.centred(w: size, h: size)
                if day == today { p.fill(spot, p.accent, radius: size / 2) } else if day == picked {
                    p.fill(spot, p.veil(0.16), radius: size / 2)
                }
                p.hit(spot, Action("cal.pick", String(day.number)), radius: size / 2)
                let ink = day == today ? p.onAccent : (inMonth ? p.text : p.subtext.alpha(0.45))
                p.text(String(day.day), in: spot, size: 11, weight: day == today || day == picked ? .semibold : .regular, color: ink,
                       align: .centre, digits: true)
                if inMonth, marked.contains(day.day) {
                    p.circle(spot.midX, spot.maxY - 3.5, 1.6, day == today ? p.onAccent : p.accent)
                }
            }
        }
    }

    // MARK: What happens

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        switch ReminderWords.read(text, picked: picked, now: WallClock.minutes()) {
        case .success(let r):
            guard reminders.add(String(r.what.prefix(200)), at: r.at) else {
                problem = tr("That is as many reminders as fit.")
                return
            }
            draft = ""
            problem = ""
            // Show the day it landed on.
            picked = WallClock.day(of: r.at)
            shown = Month(of: picked)
            save()
            arm()
        case .failure(.noTime):
            problem = tr("Add a time, such as “6pm”, “tomorrow 9:30” or “in 10 min”.")
        case .failure(.past):
            problem = tr("That time is over.")
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "cal.add":
            add()
            host.focus("cal.new")
        case "cal.delete":
            let mine = reminders.on(picked)
            guard let i = Int(action.arg), mine.indices.contains(i) else { return }
            reminders.remove(at: mine[i].at, what: mine[i].what)
            save()
            arm()
        case "cal.next": shown = shown.next
        case "cal.prev": shown = shown.previous
        case "cal.today":
            picked = WallClock.today()
            shown = Month(of: picked)
        case "cal.pick":
            guard let n = Int(action.arg) else { return }
            picked = Day(number: n)
            shown = Month(of: picked)
            problem = ""
            scroll.jump(to: 0)
        default: break
        }
        host.redraw()
    }

    override func fieldChanged(_ id: String, _ text: String) {
        guard id == "cal.new" else { return }
        draft = text
        if text.isEmpty { problem = "" }
    }

    override func fieldCommitted(_ id: String, _ text: String) {
        guard id == "cal.new" else { return }
        draft = text
        add()
    }

    override func key(_ key: Key) -> Bool {
        // The arrows walk through the days while nothing is being written.
        guard draft.isEmpty else { return false }
        let step: Int
        switch key {
        case .left: step = -1
        case .right: step = 1
        case .up: step = -7
        case .down: step = 7
        default: return false
        }
        picked = picked.adding(step)
        shown = Month(of: picked)
        return true
    }

    override func debugState() -> [String: Any] {
        load()
        return ["reminders": reminders.list.count, "coming": reminders.coming.count, "unseen": reminders.unseen,
                "picked": picked.description, "month": shown.description, "problem": !problem.isEmpty,
                "onPicked": reminders.on(picked).count, "armed": timer != nil]
    }
}
