// The Calendar tab: the picked day and its reminders at the left, its month
// at the right. "call mum 6pm" written into the line becomes a reminder, and
// the island says it when its time comes, open or closed. Kept in
// reminders.json. Events of the calendars the user follows by their link
// show on their days too (see `CalendarFeeds`); the small calendar button
// opens the list of those calendars.

import AppKit
import ConduCore

final class CalendarPanel: Panel {
    private var reminders = ReminderList(now: 0)
    private var loaded = false
    private var picked = WallClock.today()
    private var shown = Month(of: WallClock.today())
    private var draft = ""
    /// Why the last line written made no reminder.
    private var problem = ""
    private(set) var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var kept: Kept<[Reminder]> { Kept("reminders.json", gate: host.gate) }
    /// The calendars followed by their link, and their events.
    private(set) lazy var feeds = CalendarFeeds(host: host)
    /// The list of followed calendars is shown instead of the day and the month.
    private var managing = false
    /// Whose steps are shown there.
    private var provider = 0

    init(host: PanelHost) {
        super.init(id: .calendar, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        reminders = ReminderList(kept.load([]), now: WallClock.minutes())
    }

    private func save() {
        keep { [unowned self] in kept.save(reminders.list) }
    }

    // MARK: Saying reminders, also while the island is closed

    override func start() {
        load()
        let look: (Notification) -> Void = { [weak self] _ in self?.check() }
        let nc = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        observers = [
            nc.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main, using: look),
            nc.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] n in
                look(n)
                self?.feeds.zoneChanged()
            },
            nc.addObserver(forName: ControlServer.clockMoved, object: nil, queue: .main, using: look),
            workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] n in
                look(n)
                self?.feeds.wake()
            },
        ]
        check()
        feeds.start()
    }

    override func closed() { keepAgain() }

    override func stop() {
        keepAgain()
        feeds.stop()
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
        let due = reminders.takeDue(now: now, real: Int(Now.date.timeIntervalSince1970))
        if !due.isEmpty {
            save()
            for r in due {
                host.show(Popup(kind: .message, symbols: ["bell.fill", "bell"], title: r.what, body: reminderBody(r, now: now),
                                action: Action("tab", PanelID.calendar.rawValue), canWait: true, key: "reminder.\(r.at).\(r.what)",
                                sound: host.config.calendar.sound))
            }
            if host.isOpen { host.redraw() } else { host.liveChanged() }
        }
        arm()
        feeds.check()
    }

    private func reminderBody(_ r: Reminder, now: Int) -> String {
        now - r.at <= 1 ? DateText.time(r.at) : trf("Was due {}", DateText.due(r.at, now: now))
    }

    private func arm() {
        timer?.invalidate()
        timer = nil
        // On the night the clocks go back a time shows twice. One typed in between is not due though its moment is
        // over: it is looked at again as each minute begins.
        let now = Now.date, minute = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60 + 60)
        let moments = reminders.coming.map { r -> Date in
            let at = r.fires()
            return at > now ? at : minute
        }
        guard let next = moments.min() else { return }
        timer = Timer.when(next) { [weak self] _ in self?.check() }
    }

    /// (Locked calendars count as one: they can't say their events until the user has looked.)
    override var badge: Int { reminders.unseen + (feeds.lock == .open ? 0 : 1) }

    /// (The note before events may have been switched on or off.)
    override func configChanged() {
        feeds.check()
    }

    override func opened() {
        load()
        picked = WallClock.today()
        shown = Month(of: picked)
        problem = ""
        if reminders.see() { save() }
        feeds.look()
        // (The list of calendars stays up until "Done": the user goes to the
        // browser for the link in between, and the island closes meanwhile.)
        scroll.jump(to: 0)
    }

    /// Shows the list of followed calendars (Settings' "Manage…" button).
    func manage() {
        managing = true
        scroll.jump(to: 0)
        host.redraw()
    }

    // MARK: Drawing

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        if managing {
            drawCalendars(p, r)
            return
        }
        let now = WallClock.minutes(), today = WallClock.day(of: now)
        let monthW = min(270.0, r.w * 0.54)
        let (rest, left) = r.cutRight(monthW)
        drawDay(p, left.cutRight(12).1, now: now, today: today)
        drawMonth(p, rest, today: today)
    }

    private func drawDay(_ p: Painter, _ r: Rect, now: Int, today: Day) {
        let (manage, head) = r.cutTop(34).0.cutRight(26)
        let afterHead = r.cutTop(34).1
        p.iconButton(["calendar.badge.plus", "calendar"], in: manage.centred(w: 24, h: 24), Action("cal.manage"), size: 11.5,
                     color: p.subtext)
        let (title, sub) = head.cutTop(19)
        // (The month in short where both are long: "segunda-feira, 7 de dezembro".)
        let whole = DateText.weekdayDate(picked), room = title.inset(dx: 2, dy: 0)
        let long = p.measure(whole, size: 13.5, weight: .semibold).w > room.w
        p.text(long ? DateText.weekdayDate(picked, short: true) : whole, in: room, size: 13.5, weight: .semibold)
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
        if feeds.lock != .open {
            let (strip, above) = list.cutBottom(lockH(p, list.w))
            drawLock(p, strip)
            list = above.cutBottom(6).1
        }
        if !problem.isEmpty {
            let (note, below) = list.cutTop(28)
            p.text(problem, in: note.inset(dx: 4, dy: 0), size: 10.5, color: Painter.orange, lines: 2)
            list = below
        }
        let rows = dayRows()
        if rows.isEmpty {
            p.text(tr("Nothing on this day"), in: list.cutTop(24).0.inset(dx: 4, dy: 0), size: 11.5, color: p.subtext)
            return
        }
        let rowH = 26.0
        let midnight = picked.number * WallClock.dayMin
        p.scroll(in: list, contentHeight: Double(rows.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for item in rows {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH)
                y += rowH
                let (timeR, restR) = row.inset(dx: 4, dy: 0).cutLeft(DateText.twelveHour ? 58 : 40)
                switch item {
                case .mine(let i, let rem):
                    p.text(DateText.time(rem.at), in: timeR, size: 11, weight: .medium, color: rem.said ? p.subtext : p.accent, digits: true)
                    let (del, words) = restR.cutRight(22)
                    if rem.said { p.struck(rem.what, in: words.cutRight(4).1, size: 12, color: p.subtext) } else {
                        p.text(rem.what, in: words.cutRight(4).1, size: 12)
                    }
                    p.iconButton("xmark", in: del.centred(w: 20, h: 20), Action("cal.delete", String(i)), size: 8, color: p.subtext.alpha(0.8))
                case .event(let colour, let e):
                    // One that began on an earlier day is all day here, or goes on until its end.
                    let whole = e.allDay || (e.start < midnight && e.end >= midnight + WallClock.dayMin)
                    let when = whole ? tr("All day") : (e.start < midnight ? "→ " + DateText.time(e.end) : DateText.time(e.start))
                    p.text(when, in: timeR, size: whole || e.start < midnight ? 9.5 : 11, weight: .medium, color: p.subtext,
                           lines: whole ? 2 : 1, digits: true)
                    p.fill(Rect(x: restR.x, y: row.midY - 6, w: 2.5, h: 12), colour, radius: 1.2)
                    p.text(e.title, in: restR.cutLeft(8).1, size: 12)
                }
            }
        }
    }

    /// How tall the card about the locked calendars is.
    private func lockH(_ p: Painter, _ w: Double) -> Double {
        let words = feeds.lockWords ?? ""
        return 6 + 16 + min(54, p.measure(words, size: 10, width: w - 16, lines: 4).h + 2) + 5 + 22 + 7
    }

    /// The followed calendars wait for their key: why, and the button that lets macOS ask.
    private func drawLock(_ p: Painter, _ r: Rect) {
        p.card(r)
        let inner = Rect(x: r.x + 8, y: r.y + 6, w: r.w - 16, h: r.h - 13)
        let (button, upper) = inner.cutBottom(22)
        let (title, words) = upper.cutBottom(5).1.cutTop(16)
        let (sign, titleR) = title.cutLeft(16)
        p.symbol("lock.fill", in: sign.centred(w: 12, h: 12), size: 10, color: Painter.orange)
        p.text(tr("Your calendars are locked"), in: titleR, size: 11.5, weight: .semibold)
        p.text(feeds.lockWords ?? "", in: words, size: 10, color: p.subtext, lines: 4, top: true)
        let label = tr("Unlock…")
        let w = min(button.w, p.measure(label, size: 11.5, weight: .medium).w + 24)
        p.button(label, in: button.cutLeft(w).0, Action("cal.unlock"), style: .accent, size: 11.5, enabled: feeds.lock != .asking)
    }

    private enum DayRow {
        case mine(Int, Reminder)
        case event(RGBA, CalEvent)

        /// All-day events first, then everything as the day goes.
        var order: Int {
            switch self {
            case .mine(_, let r): return r.at
            case .event(_, let e): return e.allDay ? Int.min : e.start
            }
        }
    }

    /// The picked day's events and reminders, in the order they are shown.
    private func dayRows() -> [DayRow] {
        let mine = reminders.on(picked).enumerated().map { DayRow.mine($0.offset, $0.element) }
        let events = feeds.state.on(picked).map { DayRow.event($0.colour, $0.event) }
        return (events + mine).enumerated().sorted { ($0.element.order, $0.offset) < ($1.element.order, $1.offset) }.map { $0.element }
    }

    // MARK: The calendars followed

    private func drawCalendars(_ p: Painter, _ r: Rect) {
        let (head, body) = r.cutTop(26)
        let done = tr("Done")
        let doneW = p.measure(done, size: 11.5, weight: .medium).w + 22
        p.text(tr("Your calendars"), in: head.inset(dx: 2, dy: 0).cutRight(doneW + 6).1, size: 13.5, weight: .semibold)
        p.button(done, in: Rect(x: head.maxX - doneW, y: head.y + 2, w: doneW, h: 22), Action("cal.manage"), size: 11.5)

        let (listR, leftAll) = body.cutTop(6).1.cutRight(min(190.0, r.w * 0.40))
        let left = leftAll.cutRight(10).1
        let providers = FeedProvider.all
        let chosen = providers[min(provider, providers.count - 1)]

        // Whose steps: one chip each.
        var x = left.x
        for (i, pr) in providers.enumerated() {
            x += p.chip(pr.name, x: x, y: left.y, h: 22, Action("cal.provider", String(i)), selected: i == provider) + 5
        }
        let (buttons, upper) = left.cutTop(28).1.cutBottom(26)
        let steps = upper.cutBottom(4).1
        // Each step takes the lines it needs, three at most.
        var y = steps.y
        for (k, step) in chosen.steps.enumerated() {
            let words = tr(step)
            let h = min(42, max(14, p.measure(words, size: 10.5, width: steps.w - 14, lines: 3).h))
            guard y + h <= steps.maxY + 1 else { break }
            p.text("\(k + 1).", in: Rect(x: steps.x, y: y, w: 14, h: 14), size: 10.5, weight: .semibold, color: p.accent, digits: true)
            p.text(words, in: Rect(x: steps.x + 14, y: y, w: steps.w - 14, h: h), size: 10.5, color: p.text.alpha(0.85), lines: 3, top: true)
            y += h + 4
        }
        // Two buttons side by side: without the sign, then smaller, when the words are long.
        let open = trf("Open {}", chosen.name), paste = tr("Paste link")
        var size = 11.5
        var sign: String? = "doc.on.clipboard"
        func widths() -> (open: Double, paste: Double) {
            (p.measure(open, size: size, weight: .medium).w + 22, p.measure(paste, size: size, weight: .medium).w + (sign == nil ? 22 : 22 + size + 8))
        }
        if widths().open + widths().paste + 6 > buttons.w { sign = nil }
        while widths().open + widths().paste + 6 > buttons.w, size > 9.5 { size -= 0.5 }
        let w = widths()
        let openW = min(w.open, buttons.w * 0.55)
        p.button(open, in: Rect(x: buttons.x, y: buttons.y, w: openW, h: buttons.h), Action("cal.openProvider"), size: size)
        p.button(paste, in: Rect(x: buttons.x + openW + 6, y: buttons.y, w: min(w.paste, buttons.w - openW - 6), h: buttons.h), Action("cal.paste"),
                 style: .accent, symbol: sign, size: size, enabled: feeds.state.check != .checking)

        // The calendars, and what the last link came to.
        p.card(listR)
        let inner = listR.inset(dx: 8, dy: 6)
        // What the last link came to is said first; after that, that the key is wanted.
        let locked = feeds.lock != .open && feeds.state.check == .idle
        if locked {
            let h = lockH(p, listR.w)
            drawLock(p, listR.cutBottom(h).0)
        }
        let (note, rowsR) = inner.cutBottom(locked ? lockH(p, listR.w) : 54)
        let (said, good) = locked ? ("", nil) : feeds.words
        p.text(said, in: note.cutTop(4).1, size: 10, weight: good == nil ? .regular : .medium,
               color: good == true ? Painter.green : (good == false ? Painter.orange : p.subtext), lines: 4, top: true)
        let list = feeds.state.feeds, waiting = feeds.unopened
        if list.isEmpty, waiting.isEmpty {
            p.text(tr("No calendars yet"), in: rowsR.cutTop(22).0.inset(dx: 2, dy: 0), size: 11.5, color: p.subtext)
            return
        }
        let rowH = 26.0
        p.scroll(in: rowsR, contentHeight: Double(list.count + waiting.count) * rowH, &scroll) { offset in
            var y = rowsR.y - offset
            for (i, f) in list.enumerated() {
                let row = Rect(x: rowsR.x, y: y, w: rowsR.w - 4, h: rowH)
                y += rowH
                p.circle(row.x + 6, row.midY, 4, f.colour)
                let (del, rest) = row.cutLeft(16).1.cutRight(20)
                p.iconButton("xmark", in: del.centred(w: 20, h: 20), Action("cal.remove", String(i)), size: 8, color: p.subtext.alpha(0.8))
                let count = f.count.map { $0 == 1 ? tr("1 event") : trf("{} events", $0) } ?? tr("Not read yet")
                let countW = min(rest.w * 0.5, p.measure(count, size: 10, digits: true).w + 4)
                let (countR, nameR) = rest.cutRight(countW)
                p.text(f.name, in: nameR.cutRight(4).1, size: 11.5, weight: .medium)
                p.text(count, in: countR, size: 10, color: p.subtext, align: .right, digits: true)
            }
            // Those whose link can't be opened: only their name is known.
            for (i, k) in waiting.enumerated() {
                let row = Rect(x: rowsR.x, y: y, w: rowsR.w - 4, h: rowH)
                y += rowH
                let (sign, words) = row.cutLeft(16)
                p.symbol("lock.fill", in: sign.centred(w: 12, h: 12).offset(dx: -2, dy: 0), size: 9, color: p.subtext)
                let (del, rest) = words.cutRight(20)
                p.iconButton("xmark", in: del.centred(w: 20, h: 20), Action("cal.forget", String(i)), size: 8, color: p.subtext.alpha(0.8))
                p.text(k.name, in: rest.cutRight(4).1, size: 11.5, weight: .medium, color: p.subtext)
            }
        }
    }

    private func drawMonth(_ p: Painter, _ r: Rect, today: Day) {
        p.card(r)
        let inner = r.inset(dx: 8, dy: 6)
        let (head, afterHead) = inner.cutTop(24)
        let next = Rect(x: head.maxX - 22, y: head.y + 1, w: 22, h: 22)
        let prev = next.offset(dx: -24, dy: 0)
        p.iconButton("chevron.right", in: next, Action("cal.next"), size: 9.5)
        p.iconButton("chevron.left", in: prev, Action("cal.prev"), size: 9.5)
        var room = prev.x - head.x - 4
        if shown != Month(of: today) || picked != today {
            let label = tr("Today")
            let w = p.measure(label, size: 10.5, weight: .medium).w + 16
            room -= w + 8
            p.button(label, in: Rect(x: prev.x - w - 4, y: head.y + 2, w: w, h: 20), Action("cal.today"), size: 10.5)
        }
        // (In short where it would run under the button: "tháng 10 năm 2027".)
        let whole = DateText.monthYear(shown.month, shown.year), long = p.measure(whole, size: 12.5, weight: .semibold).w > room
        p.text(long ? DateText.monthYear(shown.month, shown.year, short: true) : whole, in: Rect(x: head.x + 4, y: head.y, w: room, h: head.h),
               size: 12.5, weight: .semibold)
        let first = DateText.firstWeekday(host.config.calendar.firstWeekday)
        let (names, grid) = afterHead.cutTop(16)
        for (i, cell) in names.columns(7).enumerated() {
            let wd = (first + i) % 7
            p.text(DateText.weekdayHead(wd), in: cell, size: 9.5, weight: .medium, color: p.subtext.alpha(wd >= 5 ? 0.6 : 1),
                   align: .centre)
        }
        let days = shown.grid(firstWeekday: first)
        let marked = reminders.days(in: shown)
        let events = feeds.state.days(in: shown)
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
                guard inMonth else { continue }
                // A dot for a reminder, then one per calendar: three at most.
                let dots = Array(((marked.contains(day.day) ? [p.accent] : []) + (events[day.day] ?? [])).prefix(3))
                for (k, c) in dots.enumerated() {
                    let dx = (Double(k) - Double(dots.count - 1) / 2) * 4.5
                    p.circle(spot.midX + dx, spot.maxY - 3.5, 1.6, day == today ? p.onAccent : c)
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
            // "In 30 minutes" is a length of time: kept as the moment.
            let moment = r.ahead.map { Int(Now.date.timeIntervalSince1970) + $0 * 60 }
            guard reminders.add(String(r.what.prefix(200)), at: r.at, instant: moment) else {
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
        case "cal.manage":
            managing.toggle()
            scroll.jump(to: 0)
            if !managing { feeds.settle() }
        case "cal.provider": provider = clamp(Int(action.arg) ?? 0, 0, FeedProvider.all.count - 1)
        case "cal.openProvider":
            if let url = URL(string: FeedProvider.all[min(provider, FeedProvider.all.count - 1)].page) { host.open(url) }
            return
        case "cal.paste": feeds.add(host.services.pasteboard.read(pictures: false)?.text ?? "")
        case "cal.remove":
            guard let i = Int(action.arg) else { return }
            feeds.remove(i)
        case "cal.unlock": feeds.unlock()
        case "cal.forget":
            guard let i = Int(action.arg) else { return }
            feeds.forget(i)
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
        if managing {
            guard key == .escape else { return false }
            managing = false
            return true
        }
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
                "onPicked": reminders.on(picked).count, "armed": timer != nil, "calendars": feeds.state.feeds.count,
                "events": feeds.state.events.count, "eventsOnPicked": feeds.state.on(picked).count, "managing": managing,
                "waiting": feeds.unopened.count, "lock": "\(feeds.lock)",
                "check": "\(feeds.state.check)".components(separatedBy: "(").first ?? ""]
    }
}
