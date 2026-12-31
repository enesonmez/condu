// The Calendar tab: what comes next at the left, the picked day's reminders
// and events in the middle (below it where the island is narrow), its month at
// the right. "call mum 6pm" written into the line becomes a reminder, and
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
    /// Counts down to what comes next, while the tab is open.
    private(set) var ahead: Timer?
    /// The next thing within the hour, which the closed island counts down to; and what looks for it.
    private var soon: (title: String, at: Date)?
    private var minute: Timer?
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
        feeds.changed = { [weak self] in self?.lookAhead() }
        check()
        feeds.start()
    }

    override func closed() {
        keepAgain()
        ahead?.invalidate()
        ahead = nil
    }

    override func stop() {
        closed()
        feeds.stop()
        timer?.invalidate()
        timer = nil
        minute?.invalidate()
        minute = nil
        soon = nil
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
                var popup = Popup(kind: .message, symbols: ["bell.fill", "bell"], title: r.what, body: reminderBody(r, now: now),
                                  action: Action("tab", PanelID.calendar.rawValue), canWait: true, key: "reminder.\(r.at).\(r.what)",
                                  sound: host.config.calendar.sound)
                popup.counted = true
                host.show(popup)
            }
            if host.isOpen { host.redraw() } else { host.liveChanged() }
        }
        arm()
        feeds.check()
    }

    private func reminderBody(_ r: Reminder, now: Int) -> String {
        now - r.at <= 1 ? DateText.time(r.at) : trf("Was due {}", DateText.due(r.at, now: now))
    }

    static let ahead = 60

    /// What comes within the hour. Looked at once a minute while there is something, else only when there will be.
    private func lookAhead() {
        minute?.invalidate()
        minute = nil
        let now = Now.date, clock = WallClock.minutes(), had = soon != nil
        // (Only of the first is it worked out when that is: a followed calendar can hold thousands.)
        let event = feeds.state.events.lazy.map { $0.event }.filter { !$0.allDay && $0.start > clock }.min { $0.start < $1.start }
        let events = event.map { [(title: $0.title, at: WallClock.date(minutes: $0.start))] } ?? []
        // (By the moment it will be said, which for "in 2 minutes" is not the beginning of a minute.)
        let next = (reminders.coming.map { (title: $0.what, at: $0.fires()) }.filter { $0.at > now } + events).min { $0.at < $1.at }
        soon = next.flatMap { CalendarPanel.minutes(to: $0.at) <= CalendarPanel.ahead ? $0 : nil }
        if let next = next {
            let left = soon == nil ? CalendarPanel.ahead : CalendarPanel.minutes(to: next.at) - 1
            minute = Timer.when(next.at.addingTimeInterval(Double(-left * 60))) { [weak self] _ in self?.lookAhead() }
        }
        if had != (soon != nil) { host.liveChanged() } else if had, !host.isOpen { host.redraw() }
    }

    /// How many minutes are left, the one that has begun counted as a whole: it is 1 until the moment itself.
    private static func minutes(to moment: Date) -> Int {
        Int((moment.timeIntervalSince(Now.date) / 60).rounded(.up))
    }

    override var isLive: Bool { soon != nil }

    override func drawClosed(_ p: Painter, _ layout: IslandLayout) -> Bool {
        guard let next = soon else { return false }
        let left = max(0, CalendarPanel.minutes(to: next.at)), words = trf("{} min", left)
        p.edge(1 - Double(left) / Double(CalendarPanel.ahead))
        guard !layout.onlyEdge else { return true }
        let notch = layout.rightEar.x > layout.leftEar.maxX + 1
        // Its name where the user gave the closed island room for a song's.
        let named = notch ? layout.leftEar.w > Placement.notchEar + 20 : host.config.island.musicTitle
        let (icon, rest) = notch ? (named ? layout.leftEar.cutLeft(Placement.notchEar) : (layout.leftEar, .zero)) : layout.body.inset(dx: 12, dy: 0).cutLeft(24)
        p.symbol("calendar", in: icon, size: 13, color: p.accent, weight: .medium)
        let wordsW = p.measure(words, size: 11.5, weight: .semibold, digits: true).w + 2
        let (time, name) = notch ? (layout.rightEar.inset(dx: 1, dy: 0), rest) : named ? rest.cutRight(wordsW) : (rest, .zero)
        p.text(words, in: time, size: p.size(of: words, upTo: 11.5, in: time.w - 3, weight: .semibold), weight: .semibold, align: .centre, digits: true)
        if named { p.text(next.title, in: name.inset(dx: 3, dy: 0), size: 11.5, weight: .medium) }
        return true
    }

    private func arm() {
        lookAhead()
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
        ahead?.invalidate()
        ahead = Timer.main(10, repeats: true, tolerance: 2) { [weak self] _ in self?.host.redraw() }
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
        let (month, left) = r.cutRight(214)
        drawMonth(p, month, today: today)
        let rows = dayRows(), next = picked == today ? rows.first { $0.moment > Now.date } : nil
        // Three columns, or two where the island is narrow: then the day's list lies under what comes next.
        let wide = r.w >= 560
        let side = wide ? left.cutLeft(184).0 : left.cutRight(18).1
        var (line, above) = side.cutBottom(32)
        above = above.cutBottom(6).1
        drawLine(p, line)
        if !problem.isEmpty {
            let (note, rest) = above.cutBottom(28)
            p.text(problem, in: note.inset(dx: 4, dy: 0), size: 10.5, color: Painter.orange, lines: 2)
            above = rest
        }
        let h = feeds.lock == .open ? drawFact(p, above, next, rows, today: today) : drawLock(p, above)
        drawList(p, wide ? left.cutLeft(206).1.cutRight(20).1 : above.cutTop(h + 6).1, rows, next, today: today)
    }

    /// The line a reminder is written in.
    private func drawLine(_ p: Painter, _ line: Rect) {
        p.card(line, radius: 16)
        let (addArea, fieldArea) = line.inset(dx: 5, dy: 5).cutRight(22)
        p.iconButton("plus", in: addArea, Action("cal.add"), active: !draft.trimmingCharacters(in: .whitespaces).isEmpty, size: 10)
        p.field("cal.new", in: fieldArea.inset(dx: 9, dy: 2), text: draft, placeholder: tr("call mum 6pm"))
    }

    /// What matters most, large: how long until the next thing or when it is, else which day this is. Gives back its height.
    private func drawFact(_ p: Painter, _ r: Rect, _ next: DayRow?, _ rows: [DayRow], today: Day) -> Double {
        func line(_ s: String, _ y: Double, _ size: Double, _ weight: NSFont.Weight, _ color: RGBA? = nil) {
            p.text(s, in: Rect(x: r.x, y: y, w: r.w, h: 18), size: size, weight: weight, color: color)
        }
        let whole = DateText.weekdayDate(picked), long = p.measure(whole, size: 12.5, weight: .medium).w > r.w
        let date = long ? DateText.weekdayDate(picked, short: true) : whole
        /// The way back, when another day or month is looked at.
        func back(_ h: Double) -> Double {
            guard picked != today || shown != Month(of: today) else { return h }
            let label = tr("Today"), w = p.measure(label, size: 11.5, weight: .medium).w + 26
            p.button(label, in: Rect(x: r.x, y: r.y + h + 6, w: w, h: 24), Action("cal.today"), size: 11.5)
            return h + 30
        }
        if let n = next {
            let left = CalendarPanel.minutes(to: n.moment)
            if left <= 60 { p.edge(1 - Double(left) / 60) }
            let h = p.headline(left <= 60 ? trf("In {} min", left) : DateText.time(n.order), in: r)
            line(n.title, r.y + h + 3, 14, .semibold)
            line(n.end.map { "\(DateText.time(n.order)) – \(DateText.time($0))" } ?? date, r.y + h + 21, 12, .regular, p.subtext)
            return back(h + 39)
        }
        let away = picked.number - today.number
        let day: String
        switch away {
        case 0: day = rows.isEmpty ? tr("Free today") : tr("Today")
        case 1: day = tr("Tomorrow")
        case -1: day = tr("Yesterday")
        default: day = away > 0 ? trf("In {} days", away) : trf("{} days ago", -away)
        }
        let h = p.headline(day, in: r)
        line(date, r.y + h + 3, 12.5, .medium, p.subtext)
        return back(h + 21)
    }

    /// The picked day's reminders and events.
    private func drawList(_ p: Painter, _ list: Rect, _ rows: [DayRow], _ next: DayRow?, today: Day) {
        if rows.isEmpty {
            guard picked == today, feeds.state.feeds.isEmpty, feeds.unopened.isEmpty else {
                p.text(tr("Nothing on this day"), in: list.cutTop(24).0, size: 12.5, color: p.subtext)
                return
            }
            let words = tr("A Google, Outlook or Todoist calendar can show here too.")
            let h = p.measure(words, size: 12, width: list.w, lines: 4).h
            p.text(words, in: list.cutTop(h).0, size: 12, color: p.subtext, lines: 4, top: true)
            let label = tr("Follow a calendar")
            let size = p.size(of: label, upTo: 12, in: list.w - 26)
            p.button(label, in: Rect(x: list.x, y: list.y + h + 8, w: min(list.w, p.measure(label, size: size, weight: .medium).w + 26), h: 26),
                     Action("cal.manage"), size: size)
            return
        }
        let rowH = 30.0, midnight = picked.number * WallClock.dayMin
        p.scroll(in: list, contentHeight: Double(rows.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for item in rows {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH)
                y += rowH
                guard row.maxY > list.y, row.y < list.maxY else { continue }
                var (timeR, words) = row.cutLeft(DateText.twelveHour ? 58 : 46)
                let soon = next.map { item.order == $0.order } == true
                let bar = Rect(x: words.x, y: row.midY - 9, w: 4, h: 18)
                words = words.cutLeft(12).1
                switch item {
                case .mine(let i, let rem):
                    // What takes it away shows while the pointer is on its row.
                    let over = Action("cal.row", String(i)), delete = Action("cal.delete", String(i))
                    p.hit(row.inset(dx: -4, dy: 1), over, radius: 14)
                    let (del, rest) = words.cutRight(22)
                    p.text(DateText.time(rem.at), in: timeR, size: 12, weight: .semibold, color: soon ? p.accent : p.subtext, digits: true)
                    p.fill(bar, p.accent, radius: 2)
                    if rem.said { p.struck(rem.what, in: rest.cutRight(4).1, size: 13, color: p.subtext) } else {
                        p.text(rem.what, in: rest.cutRight(4).1, size: 13, weight: soon ? .semibold : .regular)
                    }
                    p.hit(del.centred(w: 20, h: 20), delete, radius: 10)
                    if p.hovered == over || p.hovered == delete { p.symbol("xmark", in: del.centred(w: 20, h: 20), size: 9, color: p.subtext, weight: .medium) }
                case .event(let colour, let e):
                    // One that began on an earlier day is all day here, or goes on until its end.
                    let whole = e.allDay || (e.start < midnight && e.end >= midnight + WallClock.dayMin)
                    let when = whole ? tr("All day") : (e.start < midnight ? "→ " + DateText.time(e.end) : DateText.time(e.start))
                    timeR = timeR.cutRight(4).1
                    p.text(when, in: timeR, size: whole || e.start < midnight ? 9.5 : 12, weight: .semibold, color: soon ? p.accent : p.subtext,
                           lines: whole ? 2 : 1, digits: true)
                    p.fill(bar, colour, radius: 2)
                    p.text(e.title, in: words, size: 13, weight: soon ? .semibold : .regular)
                }
            }
        }
    }

    /// The followed calendars wait for their key: why, and the button that lets macOS ask. Gives back its height.
    private func drawLock(_ p: Painter, _ r: Rect, size: Double = 22) -> Double {
        var h = p.headline(tr("Your calendars are locked"), in: r, size: size) + 4
        let words = feeds.lockWords ?? "", most = max(1, Int((r.h - h - 34) / Painter.lineHeight(11)))
        let wh = p.measure(words, size: 11, width: r.w, lines: most).h
        p.text(words, in: Rect(x: r.x, y: r.y + h, w: r.w, h: wh), size: 11, color: p.subtext, lines: most, top: true)
        h += wh + 7
        let label = tr("Unlock…"), w = min(r.w, p.measure(label, size: 12, weight: .medium).w + 28)
        p.button(label, in: Rect(x: r.x, y: r.y + h, w: w, h: 26), Action("cal.unlock"), style: .accent, size: 12, enabled: feeds.lock != .asking)
        return h + 26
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

        /// When it begins, or is said; past for what lasts the day or was said.
        var moment: Date {
            switch self {
            case .mine(_, let r): return r.said ? .distantPast : r.fires()
            case .event(_, let e): return e.allDay ? .distantPast : WallClock.date(minutes: e.start)
            }
        }

        var title: String {
            switch self {
            case .mine(_, let r): return r.what
            case .event(_, let e): return e.title
            }
        }

        /// When an event is over.
        var end: Int? {
            if case .event(_, let e) = self, e.end > e.start { return e.end }
            return nil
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
        let (head, body) = r.cutTop(28)
        let done = tr("Done")
        let doneW = p.measure(done, size: 12, weight: .medium).w + 28
        p.headline(tr("Your calendars"), in: head.cutRight(doneW + 6).1, size: 22)
        p.button(done, in: Rect(x: head.maxX - doneW, y: head.y + 1, w: doneW, h: 26), Action("cal.manage"), size: 12)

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
        let inner = listR.cutLeft(8).1
        // What the last link came to is said first; after that, that the key is wanted.
        let locked = feeds.lock != .open && feeds.state.check == .idle
        let lockH = min(136, inner.h - 30)
        if locked { _ = drawLock(p, inner.cutBottom(lockH).0, size: 15) }
        let (note, rowsR) = inner.cutBottom(locked ? lockH : 54)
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
        let (head, afterHead) = r.cutTop(26)
        let next = Rect(x: head.maxX - 22, y: head.y + 2, w: 22, h: 22), prev = next.offset(dx: -24, dy: 0)
        p.iconButton("chevron.right", in: next, Action("cal.next"), size: 10)
        p.iconButton("chevron.left", in: prev, Action("cal.prev"), size: 10)
        let follow = Rect(x: prev.x - 30, y: head.y + 1, w: 24, h: 24)
        p.fill(follow, p.veil(0.08), radius: 12)
        p.iconButton(["calendar.badge.plus", "calendar"], in: follow, Action("cal.manage"), size: 11.5, says: tr("Follow a calendar"))
        // (In short where it would run under the buttons: "tháng 10 năm 2027".)
        let room = follow.x - head.x - 6
        let whole = DateText.monthYear(shown.month, shown.year), long = p.measure(whole, size: 13.5, weight: .semibold).w > room
        p.text(long ? DateText.monthYear(shown.month, shown.year, short: true) : whole, in: Rect(x: head.x + 4, y: head.y, w: room, h: head.h),
               size: 13.5, weight: .semibold)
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
            // This week is one long capsule, and today a full one in it.
            if days[(w * 7)..<(w * 7 + 7)].contains(today) {
                let h = min(rowR.h - 1, 28)
                p.fill(rowR.centred(w: rowR.w, h: h), p.veil(0.08), radius: h / 2)
            }
            for (d, cell) in rowR.columns(7).enumerated() {
                let day = days[w * 7 + d]
                let inMonth = day.month == shown.month
                let size = min(cell.w, cell.h - 1, 28)
                let spot = cell.centred(w: day == today ? cell.w : size, h: size)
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
