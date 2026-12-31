import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct NotesTab {
    static let some = [
        Note(id: 1, text: "Shopping\nmilk, eggs, coffee beans\nsomething for the cat", atMs: 1_796_000_000_000),
        Note(id: 2, text: "Ideas for the garden\n- a bench under the apple tree\n- herbs by the kitchen door", atMs: 1_796_100_000_000),
        Note(id: 3, text: "Wi-Fi at the cabin: ask Jo", atMs: 1_796_200_000_000),
        Note(id: 4, text: "A very long first line that will not fit into the narrow list at the left side of the tab at all", atMs: 1_796_300_000_000),
    ]

    /// The same without the overlong one: for the pictures in the documents.
    static let tidy: [Note] = some.dropLast() + [
        Note(id: 4, text: "Monday's meeting\n- send the slides before ten\n- ask about the budget\n- lunch with Jo at noon", atMs: 1_796_300_000_000),
    ]

    @Test func drawsWithNothingAndWithNotes() {
        let empty = FakeHost()
        let blank = NotesPanel(host: empty)
        blank.opened()
        Draw.panel(blank, "notes/empty")

        let host = FakeHost()
        host.keep("notes.json", Self.some)
        let panel = NotesPanel(host: host)
        panel.opened()
        let shown = FakeHost()
        shown.keep("notes.json", Self.tidy)
        let tidy = NotesPanel(host: shown)
        tidy.opened()
        Draw.panel(tidy, "notes/tidy")
        let p = Draw.panel(panel, "notes/some")
        Draw.panel(panel, "notes/some-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "notes/some-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        #expect(p?.fields.map(\.id) == ["note.4"], "the last written note is open")
        #expect(p?.hits.region(for: Action("note.open", "1")) != nil)
    }

    @Test func whatIsWrittenIsSavedByItself() {
        let host = FakeHost()
        let panel = NotesPanel(host: host)
        panel.opened()
        let p = Draw.panel(panel, "notes/new")
        Draw.panel(panel, "notes/new-narrow", w: Draw.narrow.w)
        let field = p?.fields.first?.id ?? ""
        #expect(field.hasPrefix("note."))
        panel.fieldChanged(field, "Call the plumber\nbefore Friday")
        func drawn() -> [String] { TextWork.count { Draw.panel(panel, "notes/one") }.drawn }
        #expect(!drawn().contains("Saved by itself"), "not said before it is so")
        panel.closed()
        #expect(drawn().contains("Saved by itself"))
        #expect(Draw.panel(panel, "notes/one")?.hits.region(id: "note.open") == nil, "one note needs no list")
        let kept: [Note] = host.kept("notes.json", [])
        #expect(kept.map(\.text) == ["Call the plumber\nbefore Friday"])

        // The next start shows it again.
        let again = NotesPanel(host: host)
        again.opened()
        #expect(again.debugState()["count"] as? Int == 1)
    }

    @Test func aLongNoteIsKeptToItsEnd() {
        let host = FakeHost()
        host.keep("notes.json", Self.some)
        let panel = NotesPanel(host: host)
        panel.opened()
        let long = String(repeating: "Minutes of the garden club. ", count: 2_000) + "The end."
        panel.fieldChanged("note.4", long)
        panel.closed()
        let kept: [Note] = host.kept("notes.json", [])
        #expect(kept.first?.text.count == long.count && kept.first?.text.hasSuffix("The end.") == true)
    }

    @Test func aBlankNoteIsNeverKeptAndOnlyOneExists() {
        let host = FakeHost()
        host.keep("notes.json", Self.some)
        let panel = NotesPanel(host: host)
        panel.opened()
        panel.act(Action("note.new"))
        panel.act(Action("note.new"))
        let p = Draw.panel(panel, "notes/blank-open")
        #expect(p?.hits.regions.filter { $0.action.id == "note.open" }.count == 5)
        #expect(host.focused.last?.hasPrefix("note.") == true)
        panel.act(Action("note.open", "2"))
        panel.closed()
        let kept: [Note] = host.kept("notes.json", Self.some)
        #expect(kept.count == 4)
    }

    @Test func deletingTakesTheOpenNoteAway() {
        let host = FakeHost()
        host.keep("notes.json", Self.some)
        let panel = NotesPanel(host: host)
        panel.opened()
        TestClock.set()
        defer { TestClock.reset() }
        func count() -> Int? { panel.debugState()["count"] as? Int }
        var p = Draw.panel(panel, "notes/before-delete")
        // The first press asks, and takes nothing away; left alone, the question goes.
        #expect(Draw.click(panel, p, "note.delete") && count() == 4)
        p = Draw.panel(panel, "notes/delete-asked")
        Draw.panel(panel, "notes/delete-asked-narrow", w: Draw.narrow.w)
        TestClock.advance(minutes: 0.06)
        #expect(Draw.click(panel, p, "note.delete") && count() == 4, "too late: it asks again")
        // It was asked about this note, not about the one opened then.
        panel.act(Action("note.open", "3"))
        panel.act(Action("note.delete"))
        #expect(count() == 4)
        panel.act(Action("note.open", "4"))
        panel.act(Action("note.delete"))
        #expect(Draw.click(panel, p, "note.delete") && count() == 3)
        let kept: [Note] = host.kept("notes.json", [])
        #expect(kept.map(\.id) == [3, 2, 1])
    }

    @Test func aDeletedNoteDoesNotComeBackThroughItsField() {
        let host = FakeHost()
        host.keep("notes.json", [Self.some[0]])
        let panel = NotesPanel(host: host)
        panel.opened()
        panel.fieldChanged("note.1", "Shopping\nmilk")
        for _ in 0..<2 { panel.act(Action("note.delete")) }
        #expect(panel.debugState()["waiting"] as? Bool == false, "nothing is left to be saved")
        // The field is still on the screen until the next draw, and a last key reaches it.
        panel.fieldChanged("note.1", "Shopping\nmilk!")
        panel.closed()
        #expect(panel.debugState()["count"] as? Int == 0)
        #expect(host.kept("notes.json", Self.some).isEmpty)
    }

    @Test func theNoteBeingWrittenInGoesToTheTop() {
        let host = FakeHost()
        host.keep("notes.json", Self.some)
        let panel = NotesPanel(host: host)
        panel.opened()
        panel.act(Action("note.open", "1"))
        panel.fieldChanged("note.1", "Shopping\nmilk, eggs, coffee beans, bread")
        panel.closed()
        let kept: [Note] = host.kept("notes.json", [])
        #expect(kept.first?.id == 1)
    }

    @Test func aBrokenFileIsPutAsideNotLost() throws {
        let host = FakeHost()
        let url = host.gate.dataDir.appendingPathComponent("notes.json")
        try Data("{ this is not what Condu wrote".utf8).write(to: url)
        let panel = NotesPanel(host: host)
        panel.opened()
        #expect(panel.debugState()["count"] as? Int == 0)
        #expect(FileManager.default.fileExists(atPath: url.path + ".bad"))
    }
}

/// What the user writes, on a disk that takes nothing for a while.
@Suite final class WhatCannotBeWritten {
    init() { TestClock.set() }
    deinit { TestClock.reset() }

    @Test func isSaidOnceAndKeptOnceThereIsRoomAgain() throws {
        let host = FakeHost(), fm = FileManager.default, folder = host.gate.dataDir.path
        let notes = NotesPanel(host: host), todo = TodoPanel(host: host), calendar = CalendarPanel(host: host)
        for panel in [notes, todo, calendar] as [Panel] { panel.opened() }
        let note = try #require(notes.debugState()["current"] as? Int)
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        notes.fieldChanged("note.\(note)", "Paint for the fence")
        notes.closed()
        notes.closed()
        for line in ["buy milk", "water the plants"] { todo.fieldCommitted("todo.new", line) }
        calendar.fieldCommitted("cal.new", "call mum 6pm")
        #expect(host.popups.map(\.title) == Array(repeating: "That couldn't be saved", count: 3), "each tab says it once")
        #expect(host.popups.allSatisfy { $0.canWait && $0.key == "unkept" }, "seen although the island is open, and one of them only")

        // Room again: the next closing keeps it, or Condu's end.
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        notes.closed()
        todo.stop()
        calendar.closed()
        let (n, t, r): ([Note], [Todo], [Reminder]) = (host.kept("notes.json", []), host.kept("todos.json", []), host.kept("reminders.json", []))
        #expect(n.map(\.text) == ["Paint for the fence"] && t.map(\.text) == ["buy milk", "water the plants"] && r.count == 1)
        #expect(host.popups.count == 3)
        // And the next trouble is news again.
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        todo.fieldCommitted("todo.new", "pay rent")
        #expect(host.popups.count == 4)
    }
}

@Suite final class TodoTab {
    init() { TestClock.set() }
    deinit { TestClock.reset() }

    func filled(tidy: Bool = false) -> (FakeHost, TodoPanel) {
        let host = FakeHost()
        let panel = TodoPanel(host: host)
        panel.opened()
        for line in ["pay rent friday", "buy milk", "report tomorrow 9:30", "water the plants", "book the train to Izmir in 3 days",
                     tidy ? "send the slides 6pm" : "a task with a great many words that goes on and on until it can no longer fit into its row 6pm"] {
            panel.fieldCommitted("todo.new", line)
        }
        return (host, panel)
    }

    @Test func onlyTheTasksInSightAreDrawn() {
        let host = FakeHost()
        host.keep("todos.json", (1...300).map { Todo(id: $0, text: "task number \($0)", done: $0 > 150, addedMs: $0) })
        let panel = TodoPanel(host: host)
        panel.opened()
        panel.act(Action("todo.fold"))
        func drawn() -> [String] {
            TextWork.count { _ = Painter.picture(width: 608, height: 204, theme: host.theme) { panel.draw($0, Rect(x: 0, y: 0, w: 608, h: 204)) } }
                .drawn.filter { $0.hasPrefix("task") }
        }
        #expect((5...8).contains(drawn().count), "of 300: \(drawn())")
        panel.scroll.jump(to: 1e9)
        #expect((5...8).contains(drawn().count), "at the end, among the done ones: \(drawn())")
    }

    @Test func drawsEmptyAndFull() {
        let host = FakeHost()
        let empty = TodoPanel(host: host)
        empty.opened()
        Draw.panel(empty, "todo/empty")
        // (Its host has to outlive the drawing.)
        let (shown, tidy) = filled(tidy: true)
        tidy.fieldChanged("todo.new", "call the bank at 4pm")
        withExtendedLifetime(shown) { _ = Draw.panel(tidy, "todo/tidy") }
        let (full, panel) = filled()
        panel.fieldChanged("todo.new", "call the bank at 4pm")
        Draw.panel(panel, "todo/some")
        Draw.panel(panel, "todo/some-narrow", w: Draw.narrow.w)
        #expect(full.popups.isEmpty)
    }

    @Test func aHalfWrittenTaskWaitsWhileTheIslandIsClosed() {
        let host = FakeHost()
        let panel = TodoPanel(host: host)
        func line(_ name: String = "scratch") -> String? { Draw.panel(panel, "todo/\(name)")?.fields.first?.text }
        panel.opened()
        panel.fieldChanged("todo.new", "call the bank about the")
        panel.closed()
        panel.opened()
        #expect(line("half-written") == "call the bank about the")
        panel.act(Action("todo.add"))
        panel.closed()
        panel.opened()
        #expect(line() == "" && panel.debugState()["open"] as? Int == 1, "added, the line is empty for the next one")
    }

    @Test func aDayInTheWordsBecomesTheDate() {
        let (host, panel) = filled()
        let kept: [Todo] = host.kept("todos.json", [])
        #expect(kept.count == 6)
        #expect(kept.first { $0.text == "Pay rent" }?.due.map { WallClock.day(of: $0) } == Day(year: 2026, month: 12, day: 11))
        #expect(kept.first { $0.text == "buy milk" }?.due == nil)
        #expect(panel.debugState()["dated"] as? Int == 4)
    }

    @Test func tickingFoldsItAwayUnderDone() {
        let (host, panel) = filled()
        var p = Draw.panel(panel, "todo/before-tick")
        let milk = (host.kept("todos.json", [Todo]())).first { $0.text == "buy milk" }!.id
        #expect(Draw.click(panel, p, "todo.toggle:\(milk)"))
        #expect(panel.debugState()["done"] as? Int == 1)
        p = Draw.panel(panel, "todo/one-done")
        #expect(p?.hits.region(for: Action("todo.toggle", String(milk))) == nil, "folded away")
        #expect(Draw.click(panel, p, "todo.fold"))
        Draw.panel(panel, "todo/done-shown-top")
        panel.scrolled(dy: -300, x: 0, y: 0)
        p = Draw.panel(panel, "todo/done-shown")
        #expect(p?.hits.region(for: Action("todo.toggle", String(milk))) != nil)
        #expect(Draw.click(panel, p, "todo.clear"))
        #expect(panel.debugState()["done"] as? Int == 0)
        #expect((host.kept("todos.json", [Todo]())).count == 5)
    }

    @Test func aTaskPastItsTimeIsStillThereAfterARestart() {
        let (host, first) = filled()
        first.closed()
        TestClock.advance(minutes: 3 * 24 * 60)
        let panel = TodoPanel(host: host)
        panel.opened()
        Draw.panel(panel, "todo/overdue")
        #expect(panel.debugState()["open"] as? Int == 6)
    }

    @Test func manyTasksScrollWithoutLeavingTheTab() {
        let host = FakeHost()
        host.keep("todos.json", (1...60).map { Todo(id: $0, text: "Task number \($0)", due: $0 % 3 == 0 ? TestClock.now + $0 * 60 : nil, addedMs: $0) })
        let panel = TodoPanel(host: host)
        panel.opened()
        Draw.panel(panel, "todo/many-top")
        panel.scrolled(dy: -400, x: 0, y: 0)
        let p = Draw.panel(panel, "todo/many")
        #expect(p?.hits.region(for: Action("todo.toggle", "60")) == nil, "the newest is at the top, scrolled away")
    }

    @Test func nothingIsAddedForAnEmptyLineOrPastTheMost() {
        let host = FakeHost()
        host.keep("todos.json", (1...Todos.most).map { Todo(id: $0, text: "t\($0)", addedMs: $0) })
        let panel = TodoPanel(host: host)
        panel.opened()
        panel.fieldCommitted("todo.new", "   ")
        panel.fieldCommitted("todo.new", "one more")
        #expect(panel.debugState()["open"] as? Int == Todos.most)
        Draw.panel(panel, "todo/full")
    }
}

@Suite final class CalendarTab {
    init() { TestClock.set() }
    deinit { TestClock.reset() }

    @Test func drawsTheMonthAndTheDay() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        Draw.panel(panel, "calendar/empty")
        for line in ["call mum 6pm", "dentist on friday at 10", "stand-up tomorrow 9:30", "Mira's birthday 12 dec"] {
            panel.fieldCommitted("cal.new", line)
        }
        panel.act(Action("cal.today"))
        panel.fieldCommitted("cal.new", "pick up the parcel from the post office before it closes at 5pm")
        let p = Draw.panel(panel, "calendar/some")
        Draw.panel(panel, "calendar/some-narrow", w: Draw.narrow.w)
        #expect(panel.debugState()["reminders"] as? Int == 5)
        #expect(panel.debugState()["onPicked"] as? Int == 2)
        #expect(p?.hits.region(for: Action("cal.pick", String(TestClock.monday.number + 4))) != nil)
    }

    @Test func aLineWithoutATimeSaysWhatIsMissing() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        panel.fieldCommitted("cal.new", "call mum")
        #expect(panel.debugState()["problem"] as? Bool == true)
        #expect(panel.debugState()["reminders"] as? Int == 0)
        Draw.panel(panel, "calendar/no-time")
        panel.fieldCommitted("cal.new", "stretch today 9am")
        #expect(panel.debugState()["problem"] as? Bool == true)
        panel.fieldCommitted("cal.new", "call mum 6pm")
        #expect(panel.debugState()["problem"] as? Bool == false)
    }

    @Test func aHalfWrittenReminderWaitsWhileTheIslandIsClosed() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        func line(_ name: String = "scratch") -> String? { Draw.panel(panel, "calendar/\(name)")?.fields.first?.text }
        panel.opened()
        panel.fieldCommitted("cal.new", "call mum")
        #expect(panel.debugState()["problem"] as? Bool == true)
        panel.closed()
        panel.opened()
        #expect(line("half-written") == "call mum" && panel.debugState()["problem"] as? Bool == false)
        panel.fieldCommitted("cal.new", "call mum 6pm")
        panel.closed()
        panel.opened()
        #expect(line() == "" && panel.debugState()["reminders"] as? Int == 1)
    }

    @Test func aPickedDayIsTheDayForWhatIsWritten() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        let friday = TestClock.monday.adding(4)
        let p = Draw.panel(panel, "calendar/pick")
        #expect(Draw.click(panel, p, "cal.pick:\(friday.number)"))
        panel.fieldCommitted("cal.new", "call mum 6pm")
        let kept: [Reminder] = host.kept("reminders.json", [])
        #expect(kept.map(\.day) == [friday])
        #expect(panel.debugState()["picked"] as? String == friday.description)
    }

    /// Some months and weekdays are longer than the others: "septiembre de 2027" beside "Hoy", "quarta-feira, 29 de set.".
    @Test func everyDayAndMonthOfAYearFitsInEveryLanguage() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        for month in 1...12 {
            panel.act(Action("cal.next"))
            for weekday in 0..<7 {
                panel.act(Action("cal.pick", String(Day(year: 2027, month: month, day: 20).number + weekday)))
                Languages.fits("calendar/2027-\(month)-\(20 + weekday)", w: Draw.narrow.w, h: Draw.narrow.h, theme: Theme()) { panel.draw($0, $1) }
            }
        }
    }

    /// Berlin, 25 October 2026: at 3:00 the clocks go back to 2:00, and it is 2:10 for the second time.
    @Test func aTimeTheClockShowsTwiceIsLookedAtOnceAMinuteUntilItComes() throws {
        setenv("TZ", "Europe/Berlin", 1)
        NSTimeZone.resetSystemTimeZone()
        Now.offset = try #require(ISO8601DateFormatter().date(from: "2026-10-25T01:10:20Z")).timeIntervalSince(Date())
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        defer {
            panel.stop()
            unsetenv("TZ")
            NSTimeZone.resetSystemTimeZone()
            TestClock.reset()
        }
        panel.start()
        panel.opened()
        #expect(WallClock.minuteOfDay(TestClock.now) == 2 * 60 + 10)
        panel.fieldCommitted("cal.new", "call 2:30")
        // Its first 2:30 was forty minutes ago: looked at when the next minute begins, not again and again.
        func wait() -> TimeInterval { panel.timer?.fireDate.timeIntervalSinceNow ?? 0 }
        #expect((5...41).contains(wait()), "in \(wait()) s")
        TestClock.advance(minutes: 10)
        #expect((5...41).contains(wait()) && host.popups.isEmpty)
        TestClock.advance(minutes: 10)
        #expect(host.popups.map(\.title) == ["Call"] && panel.timer == nil)
    }

    @Test func monthsTurnAndTodayComesBack() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        for _ in 0..<3 { panel.act(Action("cal.next")) }
        #expect(panel.debugState()["month"] as? String == "2027-03")
        let p = Draw.panel(panel, "calendar/march")
        #expect(Draw.click(panel, p, "cal.today"))
        #expect(panel.debugState()["month"] as? String == "2026-12")
        for _ in 0..<14 { panel.act(Action("cal.prev")) }
        #expect(panel.debugState()["month"] as? String == "2025-10")
        Draw.panel(panel, "calendar/back")
        #expect(panel.key(.right) && panel.key(.down))
        #expect(panel.debugState()["picked"] as? String == TestClock.monday.adding(8).description)
    }

    @Test func theIslandSaysAReminderWhenItsTimeComesAndOnlyOnce() {
        let host = FakeHost()
        host.isOpen = false
        let panel = CalendarPanel(host: host)
        panel.start()
        panel.opened()
        panel.fieldCommitted("cal.new", "tea in 10 minutes")
        panel.closed()
        #expect(panel.debugState()["armed"] as? Bool == true)
        TestClock.advance(minutes: 9)
        #expect(host.popups.isEmpty)
        TestClock.advance(minutes: 1.2)
        #expect(host.popups.map(\.title) == ["Tea"])
        #expect(host.popups.first?.canWait == true)
        #expect(host.popups.first?.action == Action("tab", "calendar"))
        #expect(panel.badge == 1)
        TestClock.advance(minutes: 5)
        #expect(host.popups.count == 1)
        // Looking at the tab takes the count away.
        panel.opened()
        #expect(panel.badge == 0)
        Draw.panel(panel, "calendar/said")
        panel.stop()
    }

    @Test func oneMissedWhileCondulWasOffIsSaidAtTheStart() {
        let host = FakeHost()
        host.keep("reminders.json", [Reminder(what: "Take the bread out", at: TestClock.now - 30)])
        let panel = CalendarPanel(host: host)
        panel.start()
        #expect(host.popups.map(\.title) == ["Take the bread out"])
        #expect(host.popups.first?.body.isEmpty == false)
        let kept: [Reminder] = host.kept("reminders.json", [])
        #expect(kept.first?.said == true)
        panel.stop()
    }

    @Test func deletingAReminderStopsItFromBeingSaid() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.start()
        panel.opened()
        panel.fieldCommitted("cal.new", "tea in 10 minutes")
        let p = Draw.panel(panel, "calendar/one")
        #expect(Draw.click(panel, p, "cal.delete:0"))
        #expect(panel.debugState()["armed"] as? Bool == false)
        TestClock.advance(minutes: 30)
        #expect(host.popups.isEmpty)
        panel.stop()
    }

    @Test func eventsOfFollowedCalendarsShowOnTheirDay() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        let m = TestClock.monday.number * 1440
        panel.feeds.pretend(["Work", "Home"], [
            (0, CalEvent(title: "Design review", start: m + 16 * 60, end: m + 17 * 60, allDay: false)),
            (1, CalEvent(title: "Public holiday", start: m, end: m + 1440, allDay: true)),
            (0, CalEvent(title: "Offsite", start: m + 17 * 1440, end: m + 19 * 1440, allDay: true)),
        ])
        panel.opened()
        panel.fieldCommitted("cal.new", "call mum 6pm")
        Draw.panel(panel, "calendar/with-events")
        #expect(panel.debugState()["eventsOnPicked"] as? Int == 2)
    }

    @Test func theLastHourBeforeTheNextThingIsCountedDown() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        #expect(panel.ahead != nil)
        panel.fieldCommitted("cal.new", "tea in 90 minutes")
        #expect(Draw.panel(panel, "calendar/later")?.edge == nil, "an hour and a half away it says when, and nothing goes on yet")
        TestClock.advance(minutes: 75)
        let p = Draw.panel(panel, "calendar/soon")
        #expect(p?.edge?.value == 0.75 && p?.edge?.action == nil, "it is no slider")
        Draw.panel(panel, "calendar/soon-narrow", w: Draw.narrow.w)
        // Another day has no next thing, and leads back.
        #expect(Draw.click(panel, p, "cal.next"))
        let away = Draw.panel(panel, "calendar/away")
        #expect(away?.hits.region(for: Action("cal.today")) != nil)
        panel.closed()
        #expect(panel.ahead == nil, "closed, nothing counts")
        panel.stop()
    }

    /// "In 2 minutes" is two minutes from this second, not from the last full minute: the countdown was gone up to a minute before it was said.
    @Test func theCountdownLastsUntilTheReminderIsSaid() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = CalendarPanel(host: host)
        panel.start()
        TestClock.advance(minutes: 50.0 / 60)
        panel.fieldCommitted("cal.new", "tea in 2 minutes")
        func closed() -> [String] {
            TextWork.count {
                Painter.picture(width: 300, height: 35, theme: host.theme) { _ = panel.drawClosed($0, Placement.layout(Draw.notch, IslandConfig(), .collapsed)) }
            }.drawn
        }
        func tab() -> [String] { TextWork.count { Draw.panel(panel, "calendar/seconds") }.drawn }
        #expect(closed() == ["2 min"] && tab().contains("In 2 min"))
        TestClock.advance(minutes: 1.1)
        #expect(closed() == ["1 min"] && tab().contains("In 1 min"))
        TestClock.advance(minutes: 0.7)
        #expect(host.popups.isEmpty && panel.isLive && closed() == ["1 min"] && tab().contains("In 1 min"), "twelve seconds are left")
        TestClock.advance(minutes: 0.25)
        #expect(host.popups.map(\.title) == ["Tea"] && !panel.isLive)
        panel.stop()
    }

    @Test func anEmptyDayLeadsToTheCalendarsUntilOneIsFollowed() {
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        panel.opened()
        func ways(_ name: String) -> Int {
            Draw.panel(panel, "calendar/\(name)")?.hits.regions.filter { $0.action == Action("cal.manage") }.count ?? 0
        }
        #expect(ways("free") == 2, "the sign over the month, and in words")
        panel.feeds.pretend(["Work"], [])
        #expect(ways("free-followed") == 1)
        panel.stop()
    }

    @Test func whatTakesAReminderOrATaskAwayShowsUnderThePointer() {
        let host = FakeHost()
        let calendar = CalendarPanel(host: host), todo = TodoPanel(host: host)
        for panel in [calendar, todo] as [Panel] { panel.opened() }
        calendar.fieldCommitted("cal.new", "tea in 10 minutes")
        todo.fieldCommitted("todo.new", "buy milk")
        for (panel, row, delete) in [(calendar, "cal.row:0", "cal.delete:0"), (todo, "todo.toggle:1", "todo.delete:1")] as [(Panel, String, String)] {
            func data(_ hovered: String?) -> Data? {
                Painter.picture(width: 608, height: 204, theme: host.theme) { p in
                    p.hovered = hovered.map(Action.init(parsing:))
                    panel.draw(p, Rect(x: 0, y: 0, w: 608, h: 204))
                    #expect(p.hits.region(for: Action(parsing: delete)) != nil, "it can be pressed without being looked for")
                }.image?.dataProvider?.data as Data?
            }
            let off = data(nil), on = data(row), over = data(delete)
            #expect(off != on && on != over && off != over, "\(row)")
        }
        calendar.stop()
    }
}
