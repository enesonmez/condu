import Foundation
import Testing
@testable import ConduCore

@Suite struct DayTests {
    @Test func daysCountFrom1970() {
        #expect(Day(year: 1970, month: 1, day: 1).number == 0)
        #expect(Day(year: 2000, month: 3, day: 1).number == 11_017)
        #expect(Day(number: 0) == Day(year: 1970, month: 1, day: 1))
        #expect(Day(number: -1) == Day(year: 1969, month: 12, day: 31))
        for n in stride(from: -800_000, through: 800_000, by: 7919) { #expect(Day(number: n).number == n) }
    }

    @Test func weekdaysStartOnMonday() {
        #expect(Day(year: 1970, month: 1, day: 1).weekday == 3, "a Thursday")
        #expect(Day(year: 2026, month: 12, day: 7).weekday == 0, "a Monday")
        #expect(Day(year: 2026, month: 12, day: 13).weekday == 6)
        #expect(Day(year: 1969, month: 12, day: 28).weekday == 6)
    }

    @Test func datesThatDoNotExistAreKnown() {
        #expect(Day(year: 2024, month: 2, day: 29).exists)
        #expect(!Day(year: 2025, month: 2, day: 29).exists)
        #expect(!Day(year: 2026, month: 4, day: 31).exists)
        #expect(Day(year: 2026, month: 2, day: 31).number == Day(year: 2026, month: 3, day: 3).number)
    }

    @Test func monthsKnowTheirLengthAndNeighbours() {
        #expect(Month(year: 2024, month: 2).days == 29)
        #expect(Month(year: 2026, month: 2).days == 28)
        #expect(Month(year: 2026, month: 12).next == Month(year: 2027, month: 1))
        #expect(Month(year: 2026, month: 1).previous == Month(year: 2025, month: 12))
    }

    @Test func theGridShowsTheWholeMonthFromTheWeeksFirstDay() {
        let december = Month(year: 2026, month: 12)   // starts on a Tuesday
        let monday = december.grid(firstWeekday: 0)
        #expect(monday.count == 42)
        #expect(monday[0] == Day(year: 2026, month: 11, day: 30))
        #expect(monday[1] == december.first)
        let sunday = december.grid(firstWeekday: 6)
        #expect(sunday[0] == Day(year: 2026, month: 11, day: 29))
        #expect(sunday[2] == december.first)
        for first in 0..<7 {
            for m in 1...12 {
                let month = Month(year: 2027, month: m)
                let g = month.grid(firstWeekday: first)
                #expect(g[0].weekday == first)
                #expect(g.contains(month.first) && g.contains(Day(year: 2027, month: m, day: month.days)))
            }
        }
    }

    @Test func theWallClockIsLocalTime() {
        let utc = TimeZone(identifier: "UTC")!, istanbul = TimeZone(identifier: "Europe/Istanbul")!
        let date = Date(timeIntervalSince1970: 1_796_652_300)   // 2026-12-07 14:05 UTC
        #expect(WallClock.minutes(date, zone: utc) == Day(year: 2026, month: 12, day: 7).number * 1440 + 14 * 60 + 5)
        #expect(WallClock.minutes(date, zone: istanbul) - WallClock.minutes(date, zone: utc) == 180)
        let m = WallClock.minutes(date, zone: istanbul)
        #expect(WallClock.date(minutes: m, zone: istanbul) == date)
        #expect(WallClock.today(date, zone: istanbul) == Day(year: 2026, month: 12, day: 7))
        #expect(WallClock.minuteOfDay(m) == 17 * 60 + 5)
        #expect(WallClock.text(minuteOfDay: 17 * 60 + 5, twelveHour: false) == "17:05")
        #expect(WallClock.text(minuteOfDay: 17 * 60 + 5, twelveHour: true) == "5:05 PM")
        #expect(WallClock.text(minuteOfDay: 5, twelveHour: true) == "12:05 AM")
        #expect(WallClock.floorDiv(-1, 1440) == -1)
    }

    @Test func aTimeTheClockSkipsComesSoonAfterAndOneItShowsTwiceIsKept() throws {
        let newYork = try #require(TimeZone(identifier: "America/New_York"))
        func shown(_ minutes: Int) -> Int { WallClock.minutes(WallClock.date(minutes: minutes, zone: newYork), zone: newYork) }
        let skipped = Day(year: 2026, month: 3, day: 8).number * 1440 + 2 * 60 + 30
        #expect((skipped...skipped + 60).contains(shown(skipped)))
        let twice = Day(year: 2026, month: 11, day: 1).number * 1440 + 60 + 30
        #expect(shown(twice) == twice)
    }
}

/// The sentences the source project's own tests read, with the same answers.
@Suite struct ReminderWordsTests {
    /// A Monday, 14:05.
    static let today = Day(year: 2026, month: 12, day: 7)
    static let now = today.number * 1440 + 14 * 60 + 5

    func got(_ text: String, picked: Day = today) -> String {
        switch ReminderWords.read(text, picked: picked, now: Self.now) {
        case .success(let r):
            let m = WallClock.minuteOfDay(r.at)
            return "\(r.what) | \(WallClock.day(of: r.at).number - Self.today.number) | \(m / 60):\(String(format: "%02d", m % 60))"
        case .failure(let why): return "\(why)"
        }
    }

    func isAt(_ what: String, _ days: Int, _ time: String) -> String { "\(what) | \(days) | \(time)" }

    @Test func aTimeAnywhereInTheWords() {
        #expect(got("call mum 6pm") == isAt("Call mum", 0, "18:00"))
        #expect(got("6pm call mum") == isAt("Call mum", 0, "18:00"))
        #expect(got("call mum at 6 pm") == isAt("Call mum", 0, "18:00"))
        #expect(got("call mum 18:30") == isAt("Call mum", 0, "18:30"))
        #expect(got("call mum @6pm") == isAt("Call mum", 0, "18:00"))
        #expect(got("remind me to call mum 6pm") == isAt("Call mum", 0, "18:00"))
        #expect(got("lunch noon tomorrow") == isAt("Lunch", 1, "12:00"))
        #expect(got("6pm") == isAt("Reminder", 0, "18:00"))
    }

    @Test func aTimeThatIsOverMeansTomorrowUnlessTodayWasSaid() {
        #expect(got("stretch 9am") == isAt("Stretch", 1, "9:00"))
        #expect(got("stretch today 9am") == "past")
    }

    @Test func withoutAmOrPmTheNextOneIsMeant() {
        #expect(got("tea at 3") == isAt("Tea", 0, "15:00"))
        #expect(got("tea at 1") == isAt("Tea", 1, "13:00"))
        #expect(got("tea at 2:30") == isAt("Tea", 0, "14:30"))
        #expect(got("run tomorrow at 8") == isAt("Run", 1, "8:00"))
        #expect(got("dinner tomorrow at 6") == isAt("Dinner", 1, "18:00"))
        #expect(got("run tomorrow 06:30") == isAt("Run", 1, "6:30"))
        #expect(got("film tonight at 9") == isAt("Film", 0, "21:00"))
    }

    @Test func daysByNameAndByDate() {
        #expect(got("dentist tomorrow 10am") == isAt("Dentist", 1, "10:00"))
        #expect(got("dentist on friday at 10") == isAt("Dentist", 4, "10:00"))
        #expect(got("meeting fri 3pm") == isAt("Meeting", 4, "15:00"))
        #expect(got("3pm wed meeting") == isAt("Meeting", 2, "15:00"))
        #expect(got("bins next monday") == isAt("Bins", 7, "9:00"))
        #expect(got("Mira's birthday 12 dec") == isAt("Mira's birthday", 5, "9:00"))
        #expect(got("Mira's birthday Jan 3rd 8pm") == isAt("Mira's birthday", 27, "20:00"))
        #expect(got("feed the cat tonight") == isAt("Feed the cat", 0, "20:00"))
        // A date that never comes is no date: the time alone counts.
        #expect(got("taxes feb 31 9am").hasSuffix("| 1 | 9:00"))
    }

    @Test func soLongFromNow() {
        #expect(got("tea in 10 minutes") == isAt("Tea", 0, "14:15"))
        #expect(got("in 2h call back") == isAt("Call back", 0, "16:05"))
        #expect(got("walk in half an hour") == isAt("Walk", 0, "14:35"))
        #expect(got("walk in an hour") == isAt("Walk", 0, "15:05"))
        #expect(got("renew in 3 days at 5pm") == isAt("Renew", 3, "17:00"))
        #expect(got("look in the attic 5pm") == isAt("Look in the attic", 0, "17:00"))
        // Hours and minutes are counted from now, also when they make whole days; days and weeks are days.
        #expect(got("call mum in 24 hours") == isAt("Call mum", 1, "14:05"))
        #expect(got("call mum in 48h") == isAt("Call mum", 2, "14:05"))
        #expect(got("call mum in 1440 minutes") == isAt("Call mum", 1, "14:05"))
        #expect(got("call mum in 2 days") == isAt("Call mum", 2, "9:00"))
        #expect(got("call mum in a week") == isAt("Call mum", 7, "9:00"))
    }

    @Test func thePickedDayCountsWhenNoneIsNamed() {
        let friday = Day(year: 2026, month: 12, day: 11)
        #expect(got("call mum 6pm", picked: friday) == isAt("Call mum", 4, "18:00"))
        #expect(got("call mum", picked: friday) == isAt("Call mum", 4, "9:00"))
        #expect(got("call mum tomorrow 6pm", picked: friday) == isAt("Call mum", 1, "18:00"))
        // A picked day that is over counts as today.
        #expect(got("call mum 6pm", picked: Day(year: 2026, month: 12, day: 1)) == isAt("Call mum", 0, "18:00"))
    }

    @Test func ordinaryWordsAndNumbersStayWords() {
        #expect(got("buy sun cream 6pm") == isAt("Buy sun cream", 0, "18:00"))
        #expect(got("pay 6.30 for 2 tickets at 5pm") == isAt("Pay 6.30 for 2 tickets", 0, "17:00"))
        #expect(got("meet at 5 Park Street 6pm") == isAt("Meet at 5 Park Street", 0, "18:00"))
        #expect(got("মাকে ফোন 6pm") == isAt("মাকে ফোন", 0, "18:00"))
        #expect(got("annemi ara 18:00") == isAt("Annemi ara", 0, "18:00"))
    }

    @Test func withoutATimeThereIsNone() {
        for t in ["call mum", "buy 2 apples", "", "   ", "version 6.30", "at"] { #expect(got(t) == "noTime", "\(t)") }
    }
}

@Suite struct ReminderListTests {
    let now = Day(year: 2026, month: 12, day: 7).number * 1440 + 14 * 60

    @Test func theyAreKeptInOrderAndFoundByDay() {
        var r = ReminderList(now: now)
        r.add("later", at: now + 300)
        r.add("sooner", at: now + 10)
        r.add("next week", at: now + 7 * 1440)
        #expect(r.list.map(\.what) == ["sooner", "later", "next week"])
        #expect(r.coming.first?.what == "sooner")
        #expect(r.on(WallClock.day(of: now)).count == 2)
        #expect(r.days(in: Month(year: 2026, month: 12)) == [7, 14])
    }

    @Test func eachIsSaidOnce() {
        var r = ReminderList(now: now)
        r.add("tea", at: now + 5)
        let got1 = r.takeDue(now: now + 4)
        #expect(got1.isEmpty)
        let got2 = r.takeDue(now: now + 5)
        #expect(got2.map(\.what) == ["tea"])
        let got3 = r.takeDue(now: now + 6)
        #expect(got3.isEmpty)
        #expect(r.coming.isEmpty)
        #expect(r.unseen == 1)
        let got4 = r.see()
        #expect(got4)
        #expect(r.unseen == 0)
        let got5 = r.see()
        #expect(!got5)
    }

    @Test func oneMissedWhileTheAppWasOffIsSaidAtTheNextStart() {
        let kept = [Reminder(what: "missed", at: now - 60)]
        var r = ReminderList(kept, now: now)
        let got6 = r.takeDue(now: now)
        #expect(got6.map(\.what) == ["missed"])
    }

    @Test func oneMissedForMoreThanAWeekIsStillSaid() {
        var r = ReminderList([Reminder(what: "long ago", at: now - 20 * 1440), Reminder(what: "done", at: now - 20 * 1440, said: true)], now: now)
        #expect(r.coming.first?.what == "long ago")
        let first = r.takeDue(now: now), second = r.takeDue(now: now + 1)
        #expect(first.map(\.what) == ["long ago"] && second.isEmpty && r.list.isEmpty)
    }

    @Test func saidOnesGoAfterAWeek() {
        var r = ReminderList(now: now)
        r.add("tea", at: now + 1)
        _ = r.takeDue(now: now + 1)
        #expect(ReminderList(r.list, now: now + 6 * 1440).list.count == 1)
        #expect(ReminderList(r.list, now: now + 8 * 1440).list.isEmpty)
    }

    @Test func thereIsAMost() {
        var r = ReminderList(now: now)
        for i in 0..<ReminderList.most {
            let got7 = r.add("r\(i)", at: now + i + 1)
            #expect(got7)
        }
        let got8 = r.add("one too many", at: now + 5)
        #expect(!got8)
    }

    @Test func removingTakesOnlyThatOne() {
        var r = ReminderList(now: now)
        r.add("a", at: now + 5)
        r.add("b", at: now + 5)
        let got9 = r.remove(at: now + 5, what: "b")
        #expect(got9)
        let got10 = r.remove(at: now + 5, what: "b")
        #expect(!got10)
        #expect(r.list.map(\.what) == ["a"])
    }

    @Test func oldFilesWithoutTheNewFieldsAreRead() throws {
        let old = Data(#"[{"what":"tea","at":100}]"#.utf8)
        let list = try JSONDecoder().decode([Reminder].self, from: old)
        #expect(list == [Reminder(what: "tea", at: 100)])
        // One given as a length of time keeps its moment, and an older Condu reads the file without it.
        let timed = Reminder(what: "tea", at: 100, instant: 6030)
        let kept = try JSONEncoder().encode([timed])
        #expect(try JSONDecoder().decode([Reminder].self, from: kept) == [timed])
        #expect(String(decoding: kept, as: UTF8.self).contains(#""instant":6030"#))
    }

    @Test func oneGivenAsALengthOfTimeGoesByTheMomentNotTheClock() {
        var r = ReminderList(now: 0)
        r.add("tea", at: 100, instant: 6000)
        r.add("call", at: 100)
        #expect(r.takeDue(now: 100, real: 5999).map(\.what) == ["call"], "the clock shows its time, the moment has not come")
        #expect(r.takeDue(now: 40, real: 6000).map(\.what) == ["tea"], "the moment has come, though the clock was set back")
    }
}

/// Reminders over the night the clocks change. `changes` is the moment they do.
@Suite struct ReminderClockChangeTests {
    struct Night: CustomTestStringConvertible {
        let zone: TimeZone, changes: Date, forward: Bool
        var testDescription: String { "\(zone.identifier) \(forward ? "forward" : "back")" }

        init(_ name: String, _ utc: String, forward: Bool) {
            zone = TimeZone(identifier: name)!
            changes = ISO8601DateFormatter().date(from: utc)!
            self.forward = forward
        }
    }

    static let nights = [
        Night("America/New_York", "2026-03-08T07:00:00Z", forward: true), Night("America/New_York", "2026-11-01T06:00:00Z", forward: false),
        Night("Europe/Berlin", "2026-03-29T01:00:00Z", forward: true), Night("Europe/Berlin", "2026-10-25T01:00:00Z", forward: false),
    ]

    /// When a reminder is said that is typed at `typed`: the list is looked at when the Calendar tab's timer
    /// would (`Timer.when`: at the moment the wall clock shows its time), and for a day after. `often`: also every
    /// minute before, as when the Mac wakes or another reminder comes.
    func said(_ text: String, typed: Date, _ zone: TimeZone, often: Bool = false) throws -> [Date] {
        let now = WallClock.minutes(typed, zone: zone)
        let r = try ReminderWords.read(text, picked: WallClock.day(of: now), now: now, real: typed, zone: zone).get()
        var list = ReminderList(now: now), out: [Date] = []
        list.add(r.what, at: r.at, instant: r.ahead.map { Int(typed.timeIntervalSince1970) + $0 * 60 })
        let first = often ? typed : max(typed, try #require(list.coming.first).fires(zone: zone))
        for minute in 0...1440 {
            let at = first.addingTimeInterval(Double(minute) * 60)
            out += list.takeDue(now: WallClock.minutes(at, zone: zone), real: Int(at.timeIntervalSince1970)).map { _ in at }
        }
        return out
    }

    @Test(arguments: nights) func theNightReallyChangesTheClock(_ n: Night) {
        let jump = n.zone.secondsFromGMT(for: n.changes) - n.zone.secondsFromGMT(for: n.changes.addingTimeInterval(-1))
        #expect(jump == (n.forward ? 3600 : -3600))
    }

    @Test(arguments: nights) func tomorrowAtNineIsNineOnThatDaysClock(_ n: Night) throws {
        let day = WallClock.today(n.changes, zone: n.zone)
        let evening = WallClock.date(minutes: day.number * 1440 - 4 * 60, zone: n.zone)
        let all = try said("call mum tomorrow 9am", typed: evening, n.zone)
        #expect(all.map { WallClock.minutes($0, zone: n.zone) } == [day.number * 1440 + 9 * 60])
        // Thirteen hours on the wall, one less or one more in truth.
        let hours = try #require(all.first).timeIntervalSince(evening) / 3600
        #expect(hours == (n.forward ? 12 : 14))
    }

    @Test(arguments: nights, [false, true]) func inHalfAnHourIsHalfAnHourAlsoOverTheChange(_ n: Night, often: Bool) throws {
        let typed = n.changes.addingTimeInterval(-600)
        let minutes = try said("tea in 30 minutes", typed: typed, n.zone, often: often).map { $0.timeIntervalSince(typed) / 60 }
        #expect(minutes == [30])
    }

    @Test(arguments: nights) func aTaskInHalfAnHourShowsWhatTheClockWillSayThen(_ n: Night) throws {
        let typed = n.changes.addingTimeInterval(-600)
        let task = try #require(Todos.parse("tea in 30 minutes", now: WallClock.minutes(typed, zone: n.zone), real: typed, zone: n.zone))
        #expect(task.due == WallClock.minutes(typed.addingTimeInterval(1800), zone: n.zone))
    }

    @Test(arguments: nights.filter(\.forward)) func aTimeTheClockSkipsIsSaidOnceSoonAfter(_ n: Night) throws {
        let day = WallClock.today(n.changes, zone: n.zone)
        let evening = WallClock.date(minutes: day.number * 1440 - 4 * 60, zone: n.zone)
        let all = try said("take the pill tomorrow 02:30", typed: evening, n.zone)
        #expect(all.count == 1)
        #expect((0...3600).contains(try #require(all.first).timeIntervalSince(n.changes)))
    }
}

@Suite struct NotesAndTodosTests {
    static let today = Day(year: 2026, month: 12, day: 7)
    static let now = today.number * 1440 + 14 * 60 + 5

    @Test func aNoteIsCalledByItsFirstWords() {
        #expect(Note(id: 1, text: "\n  Shopping \nmilk", atMs: 0).title == "Shopping")
        #expect(Note(id: 1, text: "\n  Shopping \n\n milk ", atMs: 0).preview == "milk")
        #expect(Note(id: 1, text: " \n", atMs: 0).title == "New note")
        #expect(Note(id: 1, text: "one line", atMs: 0).preview == "")
    }

    @Test func theListReadsOnlyTheStartOfALongNote() {
        let note = Note(id: 1, text: "\n\n " + String(repeating: "word ", count: 50_000) + "\nlast", atMs: 0)
        #expect(note.title.hasPrefix("word word") && note.title.count <= 1000)
        #expect(note.preview == "")
    }

    @Test func theLastWrittenComesFirstAndBlankOnesGo() {
        let n = Notes.tidied([Note(id: 1, text: "old", atMs: 1), Note(id: 2, text: "  ", atMs: 9), Note(id: 3, text: "new", atMs: 5)])
        #expect(n.map(\.text) == ["new", "old"])
        #expect(Notes.nextID(n) == 4)
        #expect(Notes.nextID([]) == 1)
    }

    @Test func aTaskWithADayGetsThatDay() throws {
        let t = try #require(Todos.parse("pay rent friday", now: Self.now))
        #expect(t.what == "Pay rent")
        #expect(t.due.map { WallClock.day(of: $0).number - Self.today.number } == 4)
    }

    @Test func aTaskWithoutATimeHasNoDate() throws {
        let t = try #require(Todos.parse("  buy milk ", now: Self.now))
        #expect(t.what == "buy milk" && t.due == nil)
        #expect(Todos.parse("   ", now: Self.now) == nil)
    }

    @Test func aTimeThatIsOverKeepsTheWordsWithoutADate() throws {
        let t = try #require(Todos.parse("report today 9am", now: Self.now))
        #expect(t.what == "report today 9am" && t.due == nil)
    }

    @Test func openTasksComeFirstDatedByDayThenTheNewest() {
        let list = [
            Todo(id: 1, text: "done old", done: true, addedMs: 1),
            Todo(id: 2, text: "undated old", addedMs: 2),
            Todo(id: 3, text: "due later", due: 900, addedMs: 3),
            Todo(id: 4, text: "undated new", addedMs: 4),
            Todo(id: 5, text: "due sooner", due: 100, addedMs: 5),
            Todo(id: 6, text: "done new", due: 50, done: true, addedMs: 6),
        ]
        #expect(Todos.ordered(list).map(\.text) == ["due sooner", "due later", "undated new", "undated old", "done new", "done old"])
    }

    @Test func overdueMeansOpenAndPastItsTime() {
        #expect(Todos.overdue(Todo(id: 1, text: "a", due: 5, addedMs: 0), now: 6))
        #expect(!Todos.overdue(Todo(id: 1, text: "a", due: 5, done: true, addedMs: 0), now: 6))
        #expect(!Todos.overdue(Todo(id: 1, text: "a", due: 7, addedMs: 0), now: 6))
        #expect(!Todos.overdue(Todo(id: 1, text: "a", addedMs: 0), now: 6))
    }
}
