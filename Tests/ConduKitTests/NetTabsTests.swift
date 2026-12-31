import AppKit
import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

/// The internet as a test wants it: what each address answers, and what was asked.
final class FakeNet: NetSource {
    var answers: (String) -> Data? = { _ in nil }
    private(set) var asked: [String] = []
    /// Said of every answer whose progress somebody wants to know.
    var parts: [Double] = []

    func bytes(_ address: String, most: Int, _ got: ((Double) -> Void)?) -> Data? {
        asked.append(address)
        if let got = got { parts.forEach(got) }
        guard let data = answers(address), data.count <= most else { return nil }
        return data
    }

    func forget() { asked = [] }
    var hosts: Set<String> { Set(asked.compactMap { URLComponents(string: $0)?.host }) }
}

extension FakeHost {
    @discardableResult
    func fakeNet(_ answers: @escaping (String) -> Data? = { _ in nil }) -> FakeNet {
        let net = FakeNet()
        net.answers = answers
        services.slots["net"] = net as NetSource
        return net
    }

    var desk: MemoryDesktop { services.desktop as! MemoryDesktop }
}

private let light = Theme.builtins().first { $0.name == "light" }!.theme

private func inTurkish(_ body: () -> Void) {
    I18n.shared.use(.tr, folder: AppResources.url("lang"))
    body()
    I18n.shared.use(.en, folder: AppResources.url("lang"))
}

// MARK: Calendars followed by their link

private func ics(_ name: String?, _ events: [(title: String, stamp: String)]) -> Data {
    var text = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n"
    if let n = name { text += "X-WR-CALNAME:\(n)\r\n" }
    for (i, e) in events.enumerated() { text += "BEGIN:VEVENT\r\nUID:\(i)\r\nSUMMARY:\(e.title)\r\n\(e.stamp)\r\nEND:VEVENT\r\n" }
    return Data((text + "END:VCALENDAR\r\n").utf8)
}

/// "DTSTART:…" for a time on the wall of this Mac, `minutes` after the test's Monday 0:00.
private func local(_ minutes: Int, length: Int = 60) -> String {
    func stamp(_ m: Int) -> String {
        let d = WallClock.day(of: TestClock.monday.number * 1440 + m), t = WallClock.minuteOfDay(m)
        return String(format: "%04d%02d%02dT%02d%02d00", d.year, d.month, d.day, t / 60, t % 60)
    }
    return "DTSTART:\(stamp(minutes))\r\nDTEND:\(stamp(minutes + length))"
}

@Suite struct CalendarFeedsTab {
    static let secret = "https://calendar.example.com/ical/private-s3cr3tt0ken/basic.ics"

    func made(_ host: FakeHost, clipboard: String = CalendarFeedsTab.secret) -> (CalendarPanel, FakeBoard) {
        let board = host.fakeBoard()
        board.copy(PasteboardContent(text: clipboard))
        let panel = CalendarPanel(host: host)
        panel.start()
        panel.opened()
        return (panel, board)
    }

    @Test func theListOfCalendarsDrawsInEveryState() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, _) = made(host)
        var p = Draw.panel(panel, "calendar/day")
        #expect(Draw.click(panel, p, "cal.manage"))
        #expect(panel.debugState()["managing"] as? Bool == true)
        p = Draw.panel(panel, "calendars/empty")
        Draw.panel(panel, "calendars/empty-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "calendars/empty-light", theme: light)
        for i in 0..<3 {
            #expect(Draw.click(panel, p, "cal.provider:\(i)"))
            Draw.panel(panel, "calendars/steps-\(FeedProvider.all[i].name.lowercased())")
            Draw.panel(panel, "calendars/steps-\(FeedProvider.all[i].name.lowercased())-narrow", w: Draw.narrow.w)
        }
        // Each service's own settings page is opened, and nothing else.
        #expect(Draw.click(panel, p, "cal.openProvider"))
        #expect(host.opened.map(\.absoluteString) == ["https://app.todoist.com/app/settings/integrations"])
        let m = TestClock.monday.number * 1440
        let long = "Product and engineering planning for the whole year"
        panel.feeds.pretend(["Work", "Family and friends, shared with everybody", "Todoist"], [
            (0, CalEvent(title: long, start: m + 600, end: m + 660, allDay: false)),
            (0, CalEvent(title: "Lunch", start: m + 720, end: m + 780, allDay: false)),
            (2, CalEvent(title: "Pay rent", start: m, end: m + 1440, allDay: true)),
        ])
        Draw.panel(panel, "calendars/three")
        Draw.panel(panel, "calendars/three-narrow", w: Draw.narrow.w)
        inTurkish {
            Draw.panel(panel, "tr/calendars")
            Draw.panel(panel, "tr/calendars-narrow", w: Draw.narrow.w)
        }
        #expect(panel.key(.escape))
        #expect(panel.debugState()["managing"] as? Bool == false)
        Draw.panel(panel, "calendar/with-calendars")
        Draw.panel(panel, "calendar/with-calendars-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "calendar/with-calendars-light", theme: light)
        panel.stop()
    }

    /// At login the network may come after Condu. The events are not on the disk: without them no meeting is announced.
    @Test func aCalendarThatCouldNotBeReadAtTheStartIsAskedAgainSoonAndNotForEver() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(), other = "https://calendar.example.com/other.ics"
        var there: Set<String> = [CalendarFeedsTab.secret, other]
        let net = host.fakeNet { there.contains($0) ? ics("Team", [("Stand-up", local(15 * 60))]) : nil }
        let (first, board) = made(host)
        first.act(Action("cal.manage"))
        first.act(Action("cal.paste"))
        board.copy(PasteboardContent(text: other))
        first.act(Action("cal.paste"))
        first.stop()
        // The next start: one answers, the other doesn't.
        there = [other]
        net.forget()
        let panel = CalendarPanel(host: host)
        panel.start()
        func next() -> TimeInterval { panel.feeds.again?.fireDate.timeIntervalSinceNow ?? 0 }
        #expect(net.asked.count == 2 && panel.feeds.state.events.count == 1 && (50...60).contains(next()))
        for n in 1...Feeds.unreadTries {
            panel.feeds.again?.fire()
            #expect(net.asked.count == 2 + n && net.asked.last == CalendarFeedsTab.secret, "only the one that is missing")
        }
        #expect(next() > 25 * 60, "it may be gone for good: from then on with the others")
        there.insert(CalendarFeedsTab.secret)
        panel.feeds.again?.fire()
        #expect(panel.feeds.state.events.count == 2 && next() > 25 * 60)
        panel.stop()
    }

    @Test func inAnotherTimeZoneTheEventsMoveWithTheClock() {
        func zone(_ name: String) {
            setenv("TZ", name, 1)
            NSTimeZone.resetSystemTimeZone()
        }
        zone("Europe/Istanbul")
        defer {
            unsetenv("TZ")
            NSTimeZone.resetSystemTimeZone()
        }
        let host = FakeHost(), written = DateFormatter()
        written.locale = Locale(identifier: "en_US_POSIX")
        written.timeZone = TimeZone(secondsFromGMT: 0)
        written.dateFormat = "yyyyMMdd'T'HHmm'00Z'"
        let call = ics("Team", [("Call", "DTSTART:" + written.string(from: Now.date.addingTimeInterval(20 * 60)))])
        let net = host.fakeNet { _ in call }
        let (panel, _) = made(host)
        panel.act(Action("cal.manage"))
        panel.act(Action("cal.paste"))
        func away() -> Int { (panel.feeds.state.events.first?.event.start ?? 0) - WallClock.minutes() }
        #expect((19...20).contains(away()))
        zone("Europe/London")
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        #expect((19...20).contains(away()), "still in twenty minutes, not in three hours: \(away())")
        // Changed while they are read: that read was for the old zone.
        var meanwhile: (() -> Void)? = {
            zone("Europe/Istanbul")
            NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        }
        net.answers = { _ in
            let change = meanwhile
            meanwhile = nil
            change?()
            return call
        }
        panel.feeds.fetchAll()
        #expect((19...20).contains(away()), "\(away())")
        // Without the network (in the plane): asked again soon, not in half an hour.
        net.answers = { _ in nil }
        zone("Europe/London")
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        #expect((50...60).contains(panel.feeds.again?.fireDate.timeIntervalSinceNow ?? 0))
        net.answers = { _ in call }
        panel.feeds.again?.fire()
        #expect((19...20).contains(away()), "\(away())")
        panel.stop()
    }

    @Test func wakingAfterHalfAnHourReadsTheCalendarsAgainButNotBefore() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet { $0 == CalendarFeedsTab.secret ? ics("Team", [("Stand-up", local(15 * 60))]) : nil }
        let (panel, _) = made(host)
        panel.act(Action("cal.manage"))
        panel.act(Action("cal.paste"))
        #expect(net.asked.count == 1)
        func next() -> TimeInterval { panel.feeds.again?.fireDate.timeIntervalSinceNow ?? 0 }
        func wake() { NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil) }
        TestClock.advance(minutes: 10)
        wake()
        #expect(next() > 25 * 60, "ten minutes: not yet")
        TestClock.advance(minutes: 21)
        wake()
        #expect((1...20).contains(next()), "asleep past the half hour: soon, not at the end of the awake timer")
        panel.feeds.again?.fire()
        #expect(net.asked.count == 2)
        wake()
        #expect(next() > 25 * 60, "and not at every wake")
        panel.stop()
    }

    @Test func openingTheTabReadsTheCalendarsAgainWhenTheLastReadIsFiveMinutesOld() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        var events = [("Stand-up", local(15 * 60))]
        let net = host.fakeNet { $0 == CalendarFeedsTab.secret ? ics("Team", events) : nil }
        let (panel, _) = made(host)
        panel.opened()
        #expect(net.asked.isEmpty, "no calendar, no question")
        panel.act(Action("cal.manage"))
        panel.act(Action("cal.paste"))
        events.append(("Dentist", local(17 * 60)))
        TestClock.advance(minutes: 4)
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 1, "read a moment ago")
        TestClock.advance(minutes: 1)
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 2 && panel.feeds.state.events.count == 2, "the new event is there")
        #expect((panel.feeds.again?.fireDate.timeIntervalSinceNow ?? 0) > 25 * 60, "and the half hour counts from here")
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 2)
        panel.stop()
    }

    @Test func namesOfDaysAndMonthsFollowTheLanguageAsItChanges() {
        #expect(DateText.weekdayLong(0) == "Monday")
        #expect(DateText.monthYear(3, 2026) == "March 2026")
        inTurkish {
            #expect(DateText.weekdayLong(0) == "Pazartesi" && DateText.monthYear(3, 2026) == "Mart 2026")
            #expect(DateText.weekdayShort(6) == "Paz")
        }
        #expect(DateText.weekdayLong(0) == "Monday" && DateText.monthYear(3, 2026) == "March 2026",
                "back in English the cached names of Turkish are not used")
    }

    @Test func aDateIsWrittenTheWayItsLanguageDoes() {
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        let day = Day(year: 2026, month: 12, day: 7), noon = WallClock.date(minutes: day.number * WallClock.dayMin + 12 * 60)
        // What macOS itself writes for that language, so no wrong spelling can be held in place here.
        for lang in Lang.allCases where lang != .en {
            I18n.shared.use(lang, folder: AppResources.url("lang"))
            let mac = DateFormatter()
            mac.locale = Locale(identifier: lang.rawValue)
            func written(_ template: String) -> String {
                mac.dateFormat = DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: mac.locale)
                return mac.string(from: noon)
            }
            #expect(DateText.weekdayDate(day) == written("EEEEdMMMM") && DateText.weekdayDate(day, short: true) == written("EEEEdMMM"), "\(lang)")
            #expect(DateText.dayName(day, today: day.adding(9)) == written("EEEdMMM"), "\(lang)")
            #expect(DateText.dayMonth(day) == written("dMMMM") && DateText.dayMonth(day, short: true) == written("dMMM"), "\(lang)")
            #expect(DateText.monthYear(12, 2026) == written("yMMMM"), "\(lang)")
        }
        for (lang, date, month) in [(Lang.en, "Monday, 7 December", "December 2026"), (.de, "Montag, 7. Dezember", "Dezember 2026"),
                                    (.es, "lunes, 7 de diciembre", "diciembre de 2026"), (.tr, "7 Aralık Pazartesi", "Aralık 2026"),
                                    (.ja, "12月7日 月曜日", "2026年12月"), (.ko, "12월 7일 월요일", "2026년 12월")] {
            I18n.shared.use(lang, folder: AppResources.url("lang"))
            #expect(DateText.weekdayDate(day) == date && DateText.monthYear(12, 2026) == month, "\(lang)")
        }
        I18n.shared.use(.en, folder: AppResources.url("lang"))
        #expect(DateText.dayName(day, today: day.adding(9)) == "Mon 7 Dec" && DateText.weekdayDate(day, short: true) == "Monday, 7 Dec")
        #expect(DateText.dayMonth(day) == "7 December" && DateText.dayMonth(day, short: true) == "7 Dec")
        for lang in Lang.allCases {
            I18n.shared.use(lang, folder: AppResources.url("lang"))
            #expect(Set((0..<7).map { DateText.weekdayHead($0) }).count == 7, "\(lang): each day has a name of its own")
            if lang == .vi { #expect(DateText.weekdayHead(0) == "T2" && DateText.weekdayHead(6) == "CN", "short on every macOS") }
        }
    }

    @Test func aPastedLinkIsCheckedAndThenFollowed() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet { $0 == CalendarFeedsTab.secret ? ics("Team", [("Stand-up", local(15 * 60)), ("Retro", local(40 * 60))]) : nil }
        var logged: [String] = []
        Log.sink = { logged.append($0) }
        defer { Log.sink = nil }
        let (panel, _) = made(host, clipboard: "  webcal://calendar.example.com/ical/private-s3cr3tt0ken/basic.ics\n")
        #expect(net.asked.isEmpty, "nothing is asked while no calendar is followed")
        panel.act(Action("cal.manage"))
        let p = Draw.panel(panel, "calendars/before-paste")
        #expect(Draw.click(panel, p, "cal.paste"))
        #expect(net.asked == [CalendarFeedsTab.secret], "webcal is asked over https, once")
        #expect(panel.feeds.state.check == .found(name: "Team", events: 2))
        #expect(panel.feeds.state.feeds.map(\.name) == ["Team"])
        Draw.panel(panel, "calendars/found")
        Draw.panel(panel, "calendars/found-narrow", w: Draw.narrow.w)
        // The link is kept sealed: the file doesn't hold it, nor does the log.
        let file = try String(contentsOf: host.gate.dataDir.appendingPathComponent("calendars.json"), encoding: .utf8)
        #expect(file.contains("Team"))
        #expect(!file.contains("s3cr3t") && !file.contains("calendar.example.com"))
        #expect(logged.allSatisfy { !$0.contains("s3cr3t") })
        // The same link again is known.
        panel.act(Action("cal.paste"))
        #expect(panel.feeds.state.check == .already)
        Draw.panel(panel, "calendars/already")
        // Back in the day view the event is on its day.
        panel.act(Action("cal.manage"))
        #expect(panel.debugState()["eventsOnPicked"] as? Int == 1)
        #expect(panel.feeds.state.check == .idle, "closing the list forgets what the last link came to")
        Draw.panel(panel, "calendar/followed")
        panel.stop()

        // After a restart the calendar is read again from its sealed link.
        net.forget()
        let again = CalendarPanel(host: host)
        again.start()
        #expect(net.asked == [CalendarFeedsTab.secret])
        #expect(again.feeds.state.feeds.map(\.count) == [2])
        // A calendar kept by another Mac (its link can't be opened here) is not followed, and not thrown away either.
        var all: [KeptFeed] = host.kept("calendars.json", [])
        all.append(KeptFeed(name: "Elsewhere", link: "bm90IHNlYWxlZCBoZXJl", colour: 3))
        host.keep("calendars.json", all)
        let third = CalendarPanel(host: host)
        third.start()
        #expect(third.feeds.state.feeds.map(\.name) == ["Team"])
        third.feeds.remove(0)
        #expect(host.kept("calendars.json", [KeptFeed]()).map(\.name) == ["Elsewhere"])
        third.stop()
        host.keep("calendars.json", Array(all.prefix(1)))
        // Removing it forgets the link and its events.
        again.opened()
        again.act(Action("cal.manage"))
        let q = Draw.panel(again, "calendars/one")
        #expect(Draw.click(again, q, "cal.remove:0"))
        #expect(again.feeds.state.feeds.isEmpty && again.feeds.state.events.isEmpty)
        #expect(host.kept("calendars.json", [KeptFeed(name: "x", link: "x", colour: 0)]).isEmpty)
        again.stop()
    }

    @Test func whatIsNoCalendarIsSaidPlainlyAndNothingIsKept() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet { $0.contains("page") ? Data("<!DOCTYPE html><html>Sign in</html>".utf8) : nil }
        var logged: [String] = []
        Log.sink = { logged.append($0) }
        defer { Log.sink = nil }
        let (panel, board) = made(host, clipboard: "call mum at 6")
        panel.act(Action("cal.manage"))
        panel.act(Action("cal.paste"))
        #expect(panel.feeds.state.check == .notALink)
        #expect(net.asked.isEmpty, "what is no link is never asked for")
        Draw.panel(panel, "calendars/not-a-link")
        Draw.panel(panel, "calendars/not-a-link-narrow", w: Draw.narrow.w)
        for (text, want, name) in [("http://calendar.example.com/a.ics", FeedCheck.notALink, "plain-http"),
                                   ("https://calendar.example.com/page-s3cr3t", FeedCheck.notCalendar, "web-page"),
                                   ("https://calendar.example.com/gone-s3cr3t.ics", FeedCheck.noAnswer, "no-answer")] {
            board.copy(PasteboardContent(text: text))
            panel.act(Action("cal.paste"))
            #expect(panel.feeds.state.check == want, "\(text)")
            Draw.panel(panel, "calendars/\(name)")
            Draw.panel(panel, "calendars/\(name)-narrow", w: Draw.narrow.w)
        }
        inTurkish {
            Draw.panel(panel, "tr/calendars-trouble")
            Draw.panel(panel, "tr/calendars-trouble-narrow", w: Draw.narrow.w)
        }
        #expect(panel.feeds.state.feeds.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: host.gate.dataDir.appendingPathComponent("calendars.json").path))
        #expect(logged.allSatisfy { !$0.contains("s3cr3t") })
        // An empty clipboard, or a picture on it, is no link either.
        board.copy(PasteboardContent(png: Data([1, 2, 3])))
        panel.act(Action("cal.paste"))
        #expect(panel.feeds.state.check == .notALink)
        panel.stop()
    }

    @Test func atMostEightCalendarsAreFollowed() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeNet { _ in ics(nil, [("x", local(600))]) }
        let (panel, board) = made(host)
        panel.act(Action("cal.manage"))
        for i in 0..<9 {
            board.copy(PasteboardContent(text: "https://calendar.google.com/calendar/ical/\(i)/basic.ics"))
            panel.act(Action("cal.paste"))
        }
        #expect(panel.feeds.state.feeds.count == 8)
        #expect(panel.feeds.state.check == .tooMany)
        #expect(Set(panel.feeds.state.feeds.map(\.name)) == ["Google Calendar"], "named after where it comes from")
        #expect(Set(panel.feeds.state.feeds.prefix(6).map(\.colourIndex)).count == 6, "each its own colour while there are colours")
        Draw.panel(panel, "calendars/eight")
        Draw.panel(panel, "calendars/eight-narrow", w: Draw.narrow.w)
        panel.act(Action("cal.manage"))
        Draw.panel(panel, "calendar/eight-calendars")
        panel.stop()
    }

    @Test func theClosedIslandCountsDownTheLastHourBeforeAnEvent() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = CalendarPanel(host: host), now = TestClock.now
        panel.feeds.pretend(["Work"], [
            (0, CalEvent(title: "Product and engineering planning", start: now + 63, end: now + 100, allDay: false)),
            (0, CalEvent(title: "Holiday", start: now + 20, end: now + 1460, allDay: true)),
        ])
        panel.start()
        #expect(!panel.isLive, "more than an hour away; one of a whole day is no time to wait for")
        let told = host.liveChanges
        TestClock.advance(minutes: 45)
        #expect(panel.isLive && host.liveChanges > told)
        let notch = Draw.notch, plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        for (name, screen, size, named) in [("notch", notch, SizeClass.collapsed, false), ("notch-named", notch, .music, true), ("edge", notch, .edge, false),
                                            ("plain", plain, .collapsed, false), ("plain-named", plain, .music, true)] {
            host.setConfig(table: "island", key: "music_title", value: "\(named)")
            let layout = Placement.layout(screen, host.config.island, size)
            let texts = TextWork.look(instead: { $0 }) {
                Draw.closed("calendar/closed-\(name)", layout, on: screen, theme: host.theme) { p in
                    #expect(panel.drawClosed(p, layout))
                    #expect(abs((p.edge?.value ?? 0) - 0.7) < 0.01, "18 of 60 minutes are left")
                }
            }
            #expect(texts.map(\.text.string) == (size == .edge ? [] : named ? ["18 min", "Product and engineering planning"] : ["18 min"]), "\(name)")
            #expect(!texts.contains { $0.text.string == "18 min" && Languages.isCut($0.text, in: $0.room.size) }, "\(name)")
            for (lang, lines) in Languages.all where size == .collapsed {
                let words = (lines["{} min"] ?? "").replacingOccurrences(of: "{}", with: "58")
                let cut = TextWork.look(instead: { $0 == "18 min" ? words : $0 }) {
                    Painter.picture(width: layout.rect.w, height: layout.rect.h, theme: host.theme) { p in _ = panel.drawClosed(p, layout) }
                }.filter { Languages.isCut($0.text, in: $0.room.size) }
                #expect(cut.isEmpty, "\(name) in \(lang.rawValue): \(words)")
            }
        }
        // Its time has come: the clock is back, until the next one.
        TestClock.advance(minutes: 19)
        #expect(!panel.isLive)
        panel.act(Action("cal.new"))
        panel.fieldCommitted("cal.new", "tea in 10 minutes")
        #expect(panel.isLive, "a reminder counts as well")
        panel.stop()
        #expect(!panel.isLive)
    }

    @Test func aNoteComesTenMinutesBeforeAnEventAndOnlyOnce() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = CalendarPanel(host: host)
        let now = TestClock.now
        panel.feeds.pretend(["Work"], [
            (0, CalEvent(title: "Design review", start: now + 15, end: now + 75, allDay: false)),
            (0, CalEvent(title: "Holiday", start: (TestClock.monday.number + 1) * 1440, end: (TestClock.monday.number + 2) * 1440, allDay: true)),
            (0, CalEvent(title: "Began already", start: now - 5, end: now + 55, allDay: false)),
        ])
        panel.start()
        #expect(host.popups.isEmpty)
        TestClock.advance(minutes: 4)
        #expect(host.popups.isEmpty, "eleven minutes away still")
        TestClock.advance(minutes: 1.2)
        #expect(host.popups.map(\.title) == ["Design review"])
        #expect(host.popups.first?.canWait == true)
        #expect(host.popups.first?.body == DateText.time(now + 15))
        // How long it still is, is said as it is when it shows, also after a while of waiting.
        func drawn(_ name: String) -> [String] {
            guard let popup = host.popups.first else { return [] }
            let layout = Placement.layout(Draw.notch, IslandConfig(), popup.size)
            return TextWork.look(instead: { $0 }) {
                Draw.closed("popups/event-\(name)", layout, on: Draw.notch, theme: host.theme) { PopupDrawing.draw($0, popup, layout, notch: true) }
            }.map(\.text.string)
        }
        #expect(drawn("ten").last == "In 10 min · \(DateText.time(now + 15))")
        #expect(host.popups.first?.sound == true)
        TestClock.advance(minutes: 3)
        #expect(host.popups.count == 1, "once")
        #expect(drawn("seven").last == "In 7 min · \(DateText.time(now + 15))")
        TestClock.advance(minutes: 7)
        #expect(drawn("begun").last == DateText.time(now + 15))
        #expect(host.popups.map(\.body) == [DateText.time(now + 15), "Started: " + DateText.time(now + 15)])
        #expect(Set(host.popups.map(\.key)).count == 1, "the one that waits gives way to the next")
        TestClock.advance(minutes: 30)
        #expect(host.popups.count == 2, "and never for a whole day")
        panel.stop()
    }

    @Test func fiveMinutesBeforeIsSaidWhenItIsSwitchedOnAndTheSoundCanBeOff() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[calendar]\nevent_reminders = false\nevent_5_min = true\nevent_start = false\nsound = false\n")
        host.isOpen = false
        let panel = CalendarPanel(host: host)
        let now = TestClock.now
        panel.feeds.pretend(["Work"], [(0, CalEvent(title: "Design review", start: now + 12, end: now + 72, allDay: false))])
        panel.start()
        TestClock.advance(minutes: 6)
        #expect(host.popups.isEmpty)
        TestClock.advance(minutes: 1.2)
        #expect(host.popups.count == 1 && host.popups.first?.sound == false)
        TestClock.advance(minutes: 10)
        #expect(host.popups.count == 1)
        panel.stop()
    }

    @Test func noNoteWhenTheyAreSwitchedOff() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[calendar]\nevent_reminders = false\nevent_start = false\n")
        host.isOpen = false
        let panel = CalendarPanel(host: host)
        let now = TestClock.now
        panel.feeds.pretend(["Work"], [(0, CalEvent(title: "Design review", start: now + 12, end: now + 72, allDay: false))])
        panel.start()
        TestClock.advance(minutes: 5)
        TestClock.advance(minutes: 8)
        #expect(host.popups.isEmpty)
        panel.stop()
    }

    @Test func aCalendarThatStopsAnsweringKeepsItsEvents() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        var up = true
        let net = host.fakeNet { _ in up ? ics("Team", [("Stand-up", local(15 * 60))]) : nil }
        let (panel, _) = made(host)
        panel.act(Action("cal.manage"))
        panel.act(Action("cal.paste"))
        #expect(panel.feeds.state.events.count == 1)
        up = false
        panel.feeds.fetchAll()
        #expect(net.asked.count == 2)
        #expect(panel.feeds.state.events.count == 1)
        #expect(panel.feeds.state.feeds.first?.count == 1)
        panel.stop()
    }
}

// MARK: The weather

@Suite struct WeatherTab {
    static let place = #"{"results":[{"name":"Lisbon","country_code":"PT","latitude":38.72,"longitude":-9.13}]}"#
    static func forecast(code: Int = 2, isDay: Int = 1) -> String {
        """
        {"current":{"temperature_2m":18.6,"apparent_temperature":17.2,"weather_code":\(code),"is_day":\(isDay)},
         "daily":{"time":["2026-12-07","2026-12-08","2026-12-09","2026-12-10"],"weather_code":[2,61,3,0],
                  "temperature_2m_max":[19.4,16.9,15.2,17.8],"temperature_2m_min":[12.1,11.7,9.4,10.2]}}
        """
    }

    static func report(_ sky: Sky = .partly, words: String = "Partly cloudy", place: String = "Lisbon", country: String = "PT", day: Bool = true,
                       now: Double = 18.6) -> WeatherReport {
        let d = TestClock.monday
        return WeatherReport(place: place, country: country, now: now, feels: now - 1.4, sky: sky, words: words, isDay: day, days: [
            DayAhead(day: d, sky: sky, high: 19.4, low: 12.1), DayAhead(day: d.adding(1), sky: .rain, high: 16.9, low: 11.7),
            DayAhead(day: d.adding(2), sky: .cloudy, high: 15.2, low: 9.4), DayAhead(day: d.adding(3), sky: .clear, high: 17.8, low: 10.2),
        ])
    }

    func made(_ host: FakeHost) -> (WidgetsPanel, WeatherTile) {
        host.fakeVolumes()
        let panel = WidgetsPanel(host: host)
        panel.start()
        return (panel, panel.weather)
    }

    /// The island is open on another tab, and one of its switches writes the settings.
    @Test func aChangedSettingAsksNothingWhileTheTabIsNotOnView() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[widgets]\nplace = \"Lisbon\"\n")
        let net = host.fakeNet { Data(($0.contains("geocoding") ? WeatherTab.place : WeatherTab.forecast()).utf8) }
        let (panel, _) = made(host)
        panel.configChanged()
        #expect(host.isOpen && net.asked.isEmpty)
        panel.opened()
        #expect(net.asked.count == 2)
        panel.closed()
        TestClock.advance(minutes: 31)
        panel.configChanged()
        #expect(net.asked.count == 2)
    }

    @Test func nothingIsAskedUntilAPlaceIsTyped() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet { Data(($0.contains("geocoding") ? WeatherTab.place : WeatherTab.forecast()).utf8) }
        let (panel, tile) = made(host)
        panel.opened()
        #expect(net.asked.isEmpty)
        var p = Draw.panel(panel, "weather/ask")
        Draw.panel(panel, "weather/ask-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "weather/ask-light", theme: light)
        #expect(Draw.click(panel, p, "weather.edit"))
        #expect(host.focused == ["weather.place"])
        #expect(panel.holdsOpen, "the island stays open while the place is typed")
        p = Draw.panel(panel, "weather/typing")
        #expect(p?.fields.map(\.id) == ["weather.place"])
        panel.fieldChanged("weather.place", "Lisb")
        Draw.panel(panel, "weather/typing-some")
        panel.fieldCommitted("weather.place", "  Lisbon ")
        #expect(host.sets == ["widgets.place=\"Lisbon\""])
        #expect(!panel.holdsOpen)
        #expect(net.asked.count == 2)
        #expect(net.hosts == ["geocoding-api.open-meteo.com", "api.open-meteo.com"])
        #expect(net.asked.first?.contains("name=Lisbon&") == true)
        #expect(tile.report?.place == "Lisbon")
        #expect((panel.debugState()["weather"] as? [String: Any])?["now"] as? String == "19°C")
        p = Draw.panel(panel, "weather/report")
        Draw.panel(panel, "weather/report-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "weather/report-light", theme: light)
        // Opening the tab again within half an hour asks nothing.
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 2)
        TestClock.advance(minutes: 31)
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 3, "the place is known: only the weather is asked again")
        // A click on the temperature switches the unit.
        #expect(Draw.click(panel, p, "weather.unit"))
        #expect(host.sets.last == "widgets.unit=\"fahrenheit\"")
        #expect((panel.debugState()["weather"] as? [String: Any])?["now"] as? String == "65°F")
        Draw.panel(panel, "weather/report-fahrenheit")
        panel.act(Action("weather.unit"))
        #expect(host.sets.last == "widgets.unit=\"celsius\"")
        // Escape leaves the place as it is.
        panel.act(Action("weather.edit"))
        #expect(panel.key(.escape))
        #expect(!panel.holdsOpen)
        #expect(tile.report != nil)
        panel.stop()
    }

    @Test func lastNightsWeatherIsNotShownAsNowOnceTheMacHasSlept() {
        TestClock.set(hour: 22, minute: 55)
        defer { TestClock.reset() }
        let host = FakeHost(config: "[widgets]\nplace = \"Lisbon\"\n")
        var up = true
        let net = host.fakeNet { up ? Data(($0.contains("geocoding") ? WeatherTab.place : WeatherTab.forecast()).utf8) : nil }
        let (panel, tile) = made(host)
        func reopen() {
            panel.closed()
            panel.opened()
        }
        panel.opened()
        #expect(net.asked.count == 2 && tile.report != nil)
        // Down for a moment the same evening: what was said half an hour ago still holds.
        up = false
        TestClock.advance(minutes: 31)
        reopen()
        #expect(net.asked.count == 3 && tile.report != nil)
        // Nine hours asleep: the clock on the wall goes on, the time the Mac has run stands still.
        TestClock.advance(minutes: 540)
        Now.ranBefore -= 540 * 60
        reopen()
        #expect(net.asked.count == 4, "it is another day: asked again")
        #expect(tile.report == nil, "last night's numbers are not now's, nor its day today")
        #expect((panel.debugState()["weather"] as? [String: Any])?["trouble"] as? String == "offline")
        Draw.panel(panel, "weather/slept-offline")
        up = true
        TestClock.advance(minutes: 0.5)
        reopen()
        #expect(tile.report != nil)
        panel.stop()
    }

    @Test func aPlaceNobodyKnowsAndAServiceThatIsDownAreToldApart() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[widgets]\nplace = \"Qqzzxxyyvv\"\n")
        var answer: Data? = Data("{}".utf8)
        let net = host.fakeNet { _ in answer }
        let (panel, _) = made(host)
        panel.opened()
        #expect((panel.debugState()["weather"] as? [String: Any])?["trouble"] as? String == "noSuchPlace")
        Draw.panel(panel, "weather/no-such-place")
        Draw.panel(panel, "weather/no-such-place-narrow", w: Draw.narrow.w)
        answer = nil
        // Not asked again at once, but soon.
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 1)
        TestClock.advance(minutes: 0.5)
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 2)
        #expect((panel.debugState()["weather"] as? [String: Any])?["trouble"] as? String == "offline")
        Draw.panel(panel, "weather/offline")
        inTurkish {
            Draw.panel(panel, "tr/weather-offline")
            Draw.panel(panel, "tr/weather-offline-narrow", w: Draw.narrow.w)
        }
        // Another place in the settings is asked for at once.
        answer = Data(WeatherTab.forecast().utf8)
        host.setConfig(table: "widgets", key: "latitude", value: "38.72")
        host.setConfig(table: "widgets", key: "longitude", value: "-9.13")
        host.setConfig(table: "widgets", key: "place", value: "\"Home\"")
        panel.configChanged()
        #expect(net.asked.last?.contains("latitude=38.72&longitude=-9.13") == true)
        #expect(net.asked.count == 3, "with a position in the settings the name isn't looked up")
        Draw.panel(panel, "weather/by-position")
        panel.stop()
    }

    @Test func aPositionAloneIsEnoughAndATypedPlaceTakesOverFromIt() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[widgets]\nlatitude = 38.7223\nlongitude = -9.1393\n")
        let net = host.fakeNet { Data(($0.contains("geocoding") ? WeatherTab.place : WeatherTab.forecast()).utf8) }
        let (panel, tile) = made(host)
        host.onConfig = { panel.configChanged() }
        panel.opened()
        #expect(net.hosts == ["api.open-meteo.com"] && net.asked.last?.contains("latitude=38.72&longitude=-9.14") == true)
        #expect(tile.report?.place == "38.72, -9.14", "without a name it is called by what was asked for")
        Draw.panel(panel, "weather/position-alone")
        Draw.panel(panel, "weather/position-alone-narrow", w: Draw.narrow.w)
        // A place typed in the tile is that place's weather, not Lisbon's under its name; nothing is asked in between.
        panel.act(Action("weather.edit"))
        panel.fieldCommitted("weather.place", "Lisbon")
        #expect(host.config.widgets.latitude == nil && host.config.widgets.longitude == nil)
        #expect(net.asked.count == 3 && net.asked[1].contains("name=Lisbon&"))
        #expect(net.asked.last?.contains("longitude=-9.13") == true && tile.report?.place == "Lisbon")
        panel.stop()
    }

    @Test func aPlaceChangedWhileTheOldOneIsAskedAboutIsAskedForNext() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[widgets]\nplace = \"Lisbon\"\n")
        let net = host.fakeNet { url in
            Data((url.contains("name=Porto") ? WeatherTab.place.replacingOccurrences(of: "Lisbon", with: "Porto")
                    : url.contains("geocoding") ? WeatherTab.place : WeatherTab.forecast()).utf8)
        }
        let held = HeldWork(host)
        let (panel, tile) = made(host)
        func waiting() -> Bool? { (panel.debugState()["weather"] as? [String: Any])?["waiting"] as? Bool }
        panel.opened()
        panel.act(Action("weather.edit"))
        panel.fieldCommitted("weather.place", "Porto")
        held.release()
        #expect(tile.report == nil && waiting() == true, "Lisbon's weather is not wanted any more: Porto is asked about")
        held.release()
        #expect(tile.report?.place == "Porto" && waiting() == false)
        // The same name with a position of its own is another place too.
        TestClock.advance(minutes: 31)
        panel.opened()
        host.setConfig(table: "widgets", key: "latitude", value: "41.15")
        host.setConfig(table: "widgets", key: "longitude", value: "-8.61")
        panel.configChanged()
        held.release()
        #expect(tile.report == nil && waiting() == true)
        held.release()
        #expect(tile.report?.place == "Porto" && net.asked.last?.contains("latitude=41.15&longitude=-8.61") == true)
        // Cleared meanwhile: nothing more is asked, and the field is there to type in.
        TestClock.advance(minutes: 31)
        panel.opened()
        for key in ["place", "latitude", "longitude"] { host.setConfig(table: "widgets", key: key, value: "\"\"") }
        panel.configChanged()
        let asked = net.asked.count
        held.release()
        held.release()
        #expect(net.asked.count == asked + 1 && tile.report == nil && waiting() == false)
        #expect(Draw.panel(panel, "weather/cleared")?.hits.region(for: Action("weather.edit")) != nil)
        panel.stop()
    }

    @Test func everySkyAndLongNamesFitTheTile() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, tile) = made(host)
        panel.opened()
        for code in [0, 1, 2, 3, 45, 51, 61, 65, 71, 80, 95] {
            let (sky, words) = Weather.describe(code)
            tile.pretend(WeatherTab.report(sky, words: words), place: "Lisbon")
            Draw.panel(panel, "weather/sky-\(code)")
        }
        tile.pretend(WeatherTab.report(.clear, words: "Clear sky", day: false), place: "Lisbon")
        Draw.panel(panel, "weather/night")
        tile.pretend(WeatherTab.report(.storm, words: "Thunderstorm", place: "Llanfairpwllgwyngyllgogerychwyrndrobwll", country: "US", now: -24.4),
                     place: "x")
        Draw.panel(panel, "weather/long")
        Draw.panel(panel, "weather/long-narrow", w: Draw.narrow.w)
        #expect((panel.debugState()["weather"] as? [String: Any])?["now"] as? String == "-12°F", "in the United States it is °F by itself")
        tile.pretend(nil, place: "Lisbon", waiting: true)
        Draw.panel(panel, "weather/looking")
        tile.pretend(WeatherTab.report(), place: "Lisbon")
        inTurkish {
            Draw.panel(panel, "tr/weather")
            Draw.panel(panel, "tr/weather-narrow", w: Draw.narrow.w)
        }
        // The timer in its narrow tile, running.
        panel.act(Action("timer.start"))
        let p = Draw.panel(panel, "weather/timer-running")
        Draw.panel(panel, "weather/timer-running-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "timer.pause"))
        Draw.panel(panel, "weather/timer-paused-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "timer.reset"))
        panel.stop()
    }

    @Test func theSkyPicturesAreDrawnForDayAndNightOnDarkAndLight() {
        let all: [Sky] = [.clear, .partly, .cloudy, .fog, .rain, .snow, .storm]
        for (name, theme) in [("sky", Theme.builtins().first { $0.name == "black" }!.theme), ("sky-light", light)] {
            let image = Draw.picture("weather/\(name)", w: Double(all.count) * 60 + 12, h: 132, theme: theme) { p in
                p.fill(Rect(x: 0, y: 0, w: Double(all.count) * 60 + 12, h: 132), theme.tint.alpha(1))
                for (i, sky) in all.enumerated() {
                    SkyPicture.draw(p, Rect(x: 12 + Double(i) * 60, y: 12, w: 48, h: 48), sky, day: true)
                    SkyPicture.draw(p, Rect(x: 12 + Double(i) * 60, y: 72, w: 48, h: 48), sky, day: false)
                }
            }
            #expect(image.map(Draw.colours) ?? 0 > 6)
        }
    }
}

// MARK: Wallpapers

/// A made-up landscape: a sky, a sun and hills, in one main colour.
func landscape(_ w: Int, _ h: Int, hue: Double, seed: Int = 0) -> CGImage {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    func color(_ h: Double, _ s: Double, _ v: Double) -> CGColor {
        let c = Theme.rgb(h: (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360), s: s, v: v)
        return CGColor(srgbRed: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255, blue: CGFloat(c.b) / 255, alpha: 1)
    }
    let sky = CGGradient(colorsSpace: nil, colors: [color(hue + 25, 0.45, 0.98), color(hue, 0.6, 0.55)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: h), options: [])
    ctx.setFillColor(color(hue + 40, 0.25, 1))
    let sunX = Double(w) * (0.25 + 0.5 * Double((seed * 37) % 10) / 10)
    ctx.fillEllipse(in: CGRect(x: sunX, y: Double(h) * 0.52, width: Double(h) * 0.2, height: Double(h) * 0.2))
    for layer in 0..<3 {
        let base = Double(h) * (0.42 - 0.12 * Double(layer))
        ctx.move(to: CGPoint(x: 0, y: 0))
        var x = 0.0
        while x <= Double(w) {
            let y = base + sin(x / Double(w) * (5 + Double(layer + seed % 3)) + Double(seed + layer)) * Double(h) * 0.07
            ctx.addLine(to: CGPoint(x: x, y: y))
            x += max(1, Double(w) / 80)
        }
        ctx.addLine(to: CGPoint(x: Double(w), y: 0))
        ctx.closePath()
        ctx.setFillColor(color(hue - 12 * Double(layer), 0.55, 0.42 - 0.11 * Double(layer)))
        ctx.fillPath()
    }
    return ctx.makeImage()!
}

func landscapeJPEG(_ w: Int, _ h: Int, hue: Double, seed: Int = 0) -> Data {
    PictureTools.jpeg(landscape(w, h, hue: hue, seed: seed), quality: 0.9)!
}

private func pixelSize(_ url: URL) -> [Int] {
    guard let s = CGImageSourceCreateWithURL(url as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, nil) else { return [] }
    return [i.width, i.height]
}

@Suite struct WallpapersTab {
    static let ids = (0..<9).map { "abcd\($0)\($0)" }

    static func wallhaven(_ ids: [String], pages: Int = 40) -> Data {
        let data = ids.map { #"{"id":"\#($0)","file_type":"image/jpeg","purity":"sfw"}"# }.joined(separator: ",")
        return Data(#"{"meta":{"last_page":\#(pages)},"data":[\#(data)]}"#.utf8)
    }

    /// The services as they answer: lists, small cards and full pictures.
    static func services(_ url: String) -> Data? {
        if url.contains("wallhaven.cc/"), let i = ids.firstIndex(where: { url.contains($0) }), i < 5, let photo = Draw.photo(["lofoten", "hills", "dunes", "lake", "forest"][i]) { return photo }
        if url.hasPrefix("https://wallhaven.cc/api/v1/search") { return wallhaven(ids) }
        if url.hasPrefix("https://th.wallhaven.cc/lg/") { return landscapeJPEG(320, 180, hue: Double(url.utf8.reduce(0) { $0 + Int($1) } * 53 % 360), seed: url.utf8.reduce(0) { $0 + Int($1) }) }
        if url.hasPrefix("https://w.wallhaven.cc/full/") { return landscapeJPEG(1600, 1200, hue: 210) }
        if url.hasPrefix("https://www.bing.com/HPImageArchive.aspx") {
            return Data(#"{"images":[{"urlbase":"/th?id=OHR.Dunes_EN-US1","title":"Dunes"},{"urlbase":"/th?id=OHR.Reef_EN-US2","title":"A reef"}]}"#.utf8)
        }
        if url.hasPrefix("https://www.bing.com/th?id=") { return landscapeJPEG(url.contains("w=320") ? 320 : 1280, url.contains("w=320") ? 180 : 720, hue: 30) }
        if url.hasPrefix("https://picsum.photos/v2/list") {
            return Data(#"[{"id":"11","author":"A. Photographer","width":5000,"height":3000},{"id":"12","author":"B","width":3000,"height":5000}]"#.utf8)
        }
        if url.hasPrefix("https://picsum.photos/id/") { return landscapeJPEG(640, 360, hue: 120) }
        return nil
    }

    /// A wallpaper of the user's own, where macOS lets an app read without asking.
    func own(_ host: FakeHost, _ name: String = "own.jpg", hue: Double = 280) -> String {
        let folder = host.gate.home.appendingPathComponent("Pictures")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try? (Draw.photo("canyon") ?? landscapeJPEG(640, 360, hue: hue, seed: 4)).write(to: url)
        host.desk.shown = [DeskSlot(screen: "1", path: url.path, scaling: 3, clipping: false)]
        return url.path
    }

    var folder: (FakeHost) -> URL { { FileGate.resolved($0.gate.dataDir).appendingPathComponent("wallpapers") } }

    static func isFull(_ url: String) -> Bool { url.hasPrefix("https://w.wallhaven.cc/full/") }
    static func isCard(_ url: String) -> Bool { url.hasPrefix("https://th.wallhaven.cc/lg/") }
    func space() { NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil) }

    /// A tab whose services do `meanwhile` while the `n`th address `like` this is on its way.
    func made(_ config: String, like: @escaping (String) -> Bool, _ n: Int = 1, meanwhile: @escaping (FakeHost, WallpapersPanel) -> Void)
        -> (FakeHost, FakeNet, WallpapersPanel) {
        TestClock.set()
        let host = FakeHost(config: config), net = host.fakeNet()
        _ = own(host)
        let panel = WallpapersPanel(host: host)
        host.onConfig = { [weak panel] in panel?.configChanged() }
        var seen = 0
        net.answers = { [unowned host, weak panel] url in
            if like(url) {
                seen += 1
                if seen == n, let panel = panel { meanwhile(host, panel) }
            }
            return WallpapersTab.services(url)
        }
        return (host, net, panel)
    }

    @Test func howMuchOfThePictureIsHereShowsOnTheEdgeUntilItIsUp() throws {
        defer { TestClock.reset() }
        let host = FakeHost(config: "[wallpapers]\nsection = \"calm\"\n"), net = host.fakeNet(WallpapersTab.services)
        TestClock.set()
        _ = own(host)
        let panel = WallpapersPanel(host: host)
        panel.opened()
        // What the tab says of itself whenever it is to be drawn again.
        var seen: [Int] = [], edges: [Double] = []
        net.parts = [0.25, 0.5, 1]
        host.onRedraw = { [weak panel] in
            guard let panel = panel, let g = panel.debugState()["got"] as? Int, g != seen.last else { return }
            seen.append(g)
            edges.append(Draw.panel(panel, "wallpapers/on-its-way")?.edge?.value ?? -1)
        }
        let first = try #require(panel.debugState()["first"] as? String)
        panel.act(Action("wall.pick", first))
        #expect(seen == [25, 50, 100] && edges == [0.25, 0.5, 1])
        #expect(panel.debugState()["got"] == nil && Draw.panel(panel, "wallpapers/up")?.edge == nil && panel.debugState()["current"] as? String == first)
        // One that is kept already isn't fetched, and the user's own neither: no line.
        seen = []
        panel.act(Action("wall.pick", "yours"))
        panel.act(Action("wall.pick", first))
        #expect(seen.isEmpty && panel.debugState()["current"] as? String == first)
        panel.closed()
    }

    @Test func aPictureOfTheDayNobodyWantsAnyMoreStaysAway() {
        defer { TestClock.reset() }
        let on = "[wallpapers]\ndaily = true\nsection = \"calm\"\n"
        // Switched off while the picture was on its way.
        let (host, _, panel) = made(on, like: Self.isFull) { host, _ in host.setConfig(table: "wallpapers", key: "daily", value: "false") }
        panel.start()
        #expect(host.desk.sets.isEmpty && panel.debugState()["trouble"] == nil && panel.debugState()["dailyRunning"] as? Bool == false)
        panel.stop()
        // The whole tab switched off.
        let (host2, _, panel2) = made(on, like: Self.isFull) { _, panel in panel.stop() }
        panel2.start()
        #expect(host2.desk.sets.isEmpty)
        // Another section instead: its picture goes up, at once and alone.
        let (host3, net3, panel3) = made(on, like: Self.isFull) { host, _ in host.setConfig(table: "wallpapers", key: "section", value: "\"nature\"") }
        panel3.start()
        #expect(host3.desk.sets.count == 1 && net3.asked.filter(Self.isFull).count >= 1)
        #expect(FileManager.default.fileExists(atPath: folder(host3).appendingPathComponent("list-nature.json").path), "nature was asked for")
        #expect(panel3.debugState()["dailyRunning"] as? Bool == false)
        panel3.stop()
    }

    @Test func whileAnAppIsInFullScreenNoServiceIsAsked() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[wallpapers]\ndaily = true\nsection = \"today\"\n"), net = host.fakeNet(WallpapersTab.services)
        _ = own(host)
        host.desk.fullscreen = true
        let panel = WallpapersPanel(host: host)
        panel.start()
        for _ in 0..<10 { space() }
        #expect(net.asked.isEmpty && host.desk.sets.isEmpty)
        host.desk.fullscreen = false
        space()
        #expect(host.desk.sets.count == 1 && net.asked.count == 3, "the two halves of the list and the picture, once it may go up")
        panel.stop()
    }

    /// A projector is plugged in and the talk begins before the picture is there. The looks must not go on asking for each other.
    @Test func aScreenAndThenAFullScreenAppWhileItIsFetchedEndInWaiting() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[wallpapers]\ndaily = true\nsection = \"calm\"\n"), held = HeldWork(host)
        host.fakeNet(WallpapersTab.services)
        _ = own(host)
        let panel = WallpapersPanel(host: host)
        func rounds() -> Int { (0..<50).first { _ in held.release() == 0 } ?? 50 }
        panel.start()
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        panel.screensSettle.flush()
        host.desk.fullscreen = true
        #expect(rounds() < 5)
        #expect(host.desk.sets.isEmpty && panel.debugState()["dailyRunning"] as? Bool == false)
        host.desk.fullscreen = false
        space()
        #expect(rounds() < 5 && host.desk.sets.count == 1, "its end puts it up")
        panel.stop()
    }

    @Test func aPictureOfTheDayThatDoesNotArriveIsNotAskedForAtEveryChangeOfTheSpace() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[wallpapers]\ndaily = true\nsection = \"calm\"\n")
        let net = host.fakeNet { Self.isFull($0) ? nil : WallpapersTab.services($0) }
        _ = own(host)
        let panel = WallpapersPanel(host: host)
        panel.start()
        for _ in 0..<10 { space() }
        #expect(net.asked.filter(Self.isFull).count == 1)
        net.answers = WallpapersTab.services
        TestClock.advance(minutes: 1)
        space()
        #expect(host.desk.sets.count == 1, "a while later it is")
        panel.stop()
    }

    @Test func screensThatComeWhileAPictureIsFetchedGetItToo() {
        defer { TestClock.reset() }
        let (host, _, panel) = made("[wallpapers]\ndaily = true\nsection = \"calm\"\n", like: Self.isFull, 2) { host, panel in
            // The second full picture is the one for the larger screen: a third screen comes meanwhile.
            host.desk.shown.append(DeskSlot(screen: "3", path: (host.desk.shown[0].path as NSString).deletingLastPathComponent + "/wh-older1-jpg_640x360.jpg"))
            NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
            panel.screensSettle.flush()
        }
        panel.start()
        let old = (host.desk.shown[0].path as NSString).deletingLastPathComponent + "/wh-older1-jpg_640x360.jpg"
        host.desk.size = PixelSize(1280, 720)
        host.desk.shown.append(DeskSlot(screen: "2", path: old))
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        panel.screensSettle.flush()
        #expect(host.desk.shown.count == 3 && !host.desk.shown.contains { $0.path == old }, "\(host.desk.shown.map(\.path))")
        panel.stop()
    }

    @Test func aClickDoesNotWaitForTheSmallCards() throws {
        defer { TestClock.reset() }
        let (host, net, panel) = made("", like: Self.isCard, 3) { _, panel in panel.act(Action("wall.pick", "wh-abcd00-jpg")) }
        panel.start()
        panel.opened()
        #expect(host.desk.sets.count == 1)
        #expect(net.asked.firstIndex(where: Self.isFull) == 4, "after the list and the three cards that were on their way")
        #expect(net.asked.filter(Self.isCard).count == 9 && panel.debugState()["cards"] as? Int == 10, "the others come afterwards, each once")
        panel.stop()
    }

    @Test func anotherSectionDoesNotWaitForTheCardsOfTheOneBefore() {
        defer { TestClock.reset() }
        // (The sections of the same service would share their made-up pictures.)
        let (host, net, panel) = made("", like: Self.isCard, 3) { _, panel in panel.act(Action("wall.section", "photos")) }
        defer { withExtendedLifetime(host) {} }
        panel.start()
        panel.opened()
        #expect(net.asked.filter(Self.isCard).count == 3, "no more of them")
        #expect(panel.debugState()["section"] as? String == "photos" && panel.debugState()["cards"] as? Int == 2, "only what is on view is held")
        // Back again: the rest is fetched then.
        panel.act(Action("wall.section", "calm"))
        #expect(net.asked.filter(Self.isCard).count == 9 && panel.debugState()["cards"] as? Int == 10)
        panel.stop()
        // And none once the tab is switched off.
        let (host2, net2, panel2) = made("", like: Self.isCard, 3) { _, panel in
            panel.closed()
            panel.stop()
        }
        defer { withExtendedLifetime(host2) {} }
        panel2.start()
        panel2.opened()
        #expect(net2.asked.filter(Self.isCard).count == 3)
    }

    @Test func nothingIsAskedBeforeTheTabIsOpened() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet(WallpapersTab.services)
        let panel = WallpapersPanel(host: host)
        panel.start()
        TestClock.advance(minutes: 120)
        #expect(net.asked.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: folder(host).path))
        panel.stop()
    }

    @Test func openingTheTabGetsTodaysPicturesAndTheirCards() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet(WallpapersTab.services)
        _ = own(host)
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        var state = panel.debugState()
        #expect(state["section"] as? String == "calm")
        #expect(state["pictures"] as? Int == 9)
        #expect(state["cards"] as? Int == 10, "nine pictures and the user's own")
        #expect(state["current"] as? String == "yours")
        #expect(net.hosts == ["wallhaven.cc", "th.wallhaven.cc"])
        #expect(net.asked.count == 10, "the list and nine cards; no full picture yet")
        let small = try FileManager.default.contentsOfDirectory(atPath: folder(host).appendingPathComponent("small").path)
        #expect(small.count == 9)
        var p = Draw.panel(panel, "wallpapers/calm")
        Draw.panel(panel, "wallpapers/calm-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "wallpapers/calm-light", theme: light)
        inTurkish {
            Draw.panel(panel, "tr/wallpapers")
            Draw.panel(panel, "tr/wallpapers-narrow", w: Draw.narrow.w)
        }
        // Opening again the same day asks for nothing: list and cards are kept.
        panel.closed()
        #expect(panel.debugState()["cards"] as? Int == 0, "a closed tab holds no pictures")
        panel.opened()
        #expect(net.asked.count == 10)
        #expect(panel.debugState()["cards"] as? Int == 10)
        // Another section is another list.
        // The one under the pointer is shown large; pointing at it changes nothing.
        func picture(_ on: String?) -> Data? {
            Painter.picture(width: Draw.usual.w, height: Draw.usual.h, theme: host.theme) { q in
                q.hovered = on.map(Action.init(parsing:))
                panel.draw(q, Rect(x: 0, y: 0, w: Draw.usual.w, h: Draw.usual.h))
            }.image?.dataProvider?.data as Data?
        }
        let before = panel.debugState()["current"] as? String
        // (As the pointer does it on the island, over a small one and over the large one.)
        let seen: [String] = try DispatchQueue.main.sync {
            _ = NSApplication.shared
            let canvas = IslandCanvas(frame: NSRect(x: 0, y: 0, width: Draw.usual.w, height: Draw.usual.h))
            canvas.hits = try #require(p?.hits)
            return try canvas.hits.regions.filter { $0.action.id == "wall.pick" }.map { region in
                canvas.mouseMoved(with: try #require(NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: region.rect.midX, y: Draw.usual.h - region.rect.midY), modifierFlags: [],
                                                                        timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)))
                return canvas.hovered == region.action ? "" : region.action.arg
            }
        }
        #expect(seen.count > 2 && seen.allSatisfy(\.isEmpty), "not noticed: \(seen)")
        let untouched = picture(nil), on = picture("wall.pick:\(panel.debugState()["first"] ?? "")"), beside = picture(nil)
        #expect(on != untouched && beside != untouched, "it stays large in the gap to the next")
        panel.closed()
        panel.opened()
        #expect(picture(nil) == untouched, "opened again, the one on the desktop")
        #expect(panel.debugState()["current"] as? String == before && panel.debugState()["changing"] as? Bool == false)
        #expect(Draw.click(panel, p, "wall.section:today"))
        state = panel.debugState()
        #expect(state["section"] as? String == "today")
        #expect(state["pictures"] as? Int == 2)
        #expect(state["first"] as? String == "OHR.Dunes_EN-US1")
        #expect(net.hosts.contains("www.bing.com"))
        p = Draw.panel(panel, "wallpapers/today")
        #expect(Draw.click(panel, p, "wall.section:photos"))
        #expect(panel.debugState()["pictures"] as? Int == 1, "only the wide photo")
        Draw.panel(panel, "wallpapers/photos")
        // Scrolled to the end, the last row is whole.
        panel.act(Action("wall.section", "calm"))
        panel.scrolled(dy: -400, x: 0, y: 0)
        Draw.panel(panel, "wallpapers/calm-scrolled")
        panel.stop()
    }

    @Test func aClickPutsThePictureOnTheDesktopCutToTheScreen() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet(WallpapersTab.services)
        let mine = own(host)
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        var p = Draw.panel(panel, "wallpapers/before")
        let id = "wh-abcd33-jpg"
        net.forget()
        #expect(Draw.click(panel, p, "wall.pick:\(id)"))
        let file = folder(host).appendingPathComponent("\(id)_640x360.jpg")
        #expect(net.asked == ["https://w.wallhaven.cc/full/ab/wallhaven-abcd33.jpg"])
        #expect(host.desk.sets == [file.path])
        #expect(pixelSize(file) == [640, 360], "cut to the screen exactly, whatever shape it came in")
        #expect(panel.debugState()["current"] as? String == id)
        #expect(panel.debugState()["changing"] as? Bool == false)
        // The user's own wallpaper was remembered, by its place only.
        let kept = try JSONDecoder().decode(WallKept.self, from: Data(contentsOf: folder(host).appendingPathComponent("kept.json")))
        #expect(kept.yours == [DeskSlot(screen: "1", path: mine, scaling: 3, clipping: false)])
        #expect(FileManager.default.fileExists(atPath: mine))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder(host).path).filter { $0.hasPrefix("own") || $0.hasPrefix("yours") }.isEmpty,
                "no copy of it is made")
        p = Draw.panel(panel, "wallpapers/chosen")
        Draw.panel(panel, "wallpapers/chosen-narrow", w: Draw.narrow.w)
        // The same one again does nothing; another one is fetched once.
        panel.act(Action("wall.pick", id))
        #expect(host.desk.sets.count == 1)
        panel.act(Action("wall.pick", "wh-abcd55-jpg"))
        panel.act(Action("wall.pick", id))
        #expect(host.desk.sets.count == 3)
        #expect(net.asked.count == 2, "a picture already fetched is not fetched again")
        // "Yours" goes back to where the user's own was, fitted as it was.
        #expect(Draw.click(panel, p, "wall.pick:yours"))
        #expect(host.desk.shown == [DeskSlot(screen: "1", path: mine, scaling: 3, clipping: false)])
        #expect(panel.debugState()["current"] as? String == "yours")
        Draw.panel(panel, "wallpapers/back-to-yours")
        panel.stop()
    }

    @Test func thePictureOfTheDayWaitsWhileAnAppHasAScreenToItself() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[wallpapers]\ndaily = true\nsection = \"nature\"\n")
        host.fakeNet(WallpapersTab.services)
        host.desk.fullscreen = true
        let panel = WallpapersPanel(host: host)
        panel.start()
        defer { panel.stop() }
        #expect(host.desk.sets.isEmpty, "it would go to that app's Space and be gone with it")
        #expect(panel.debugState()["trouble"] == nil && panel.debugState()["dailyRunning"] as? Bool == false)
        // The film ends: macOS says the Space in front changed.
        host.desk.fullscreen = false
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        #expect(host.desk.sets.count == 1)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        #expect(host.desk.sets.count == 1, "once a day")
    }

    @Test func aScreenThatComesLaterGetsThePictureOfTheDayInPlaceOfAnOldOneOfOurs() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[wallpapers]\ndaily = true\nsection = \"nature\"\n")
        host.fakeNet(WallpapersTab.services)
        let panel = WallpapersPanel(host: host)
        panel.start()
        defer { panel.stop() }
        let today = try #require(host.desk.shown.first?.path)
        // macOS gives it back what it showed when it was last there; the third shows a picture of the user's.
        let old = folder(host).appendingPathComponent("wh-older1-jpg_640x360.jpg").path
        host.desk.shown += [DeskSlot(screen: "2", path: old), DeskSlot(screen: "3", path: "/Users/sam/Pictures/own.jpg")]
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        #expect(panel.screensSettle.waiting && host.desk.sets.count == 1, "several notices come for one screen")
        panel.screensSettle.flush()
        #expect(host.desk.shown.map(\.path) == [today, today, "/Users/sam/Pictures/own.jpg"])
        #expect(host.desk.sets.count == 2, "the first screen is left alone too")
        // Without the notice (Condu wasn't running, a film was on) the next look sees to it.
        host.desk.shown[1].path = old
        TestClock.advance(minutes: 180)
        #expect(host.desk.shown.map(\.path) == [today, today, "/Users/sam/Pictures/own.jpg"])
        // One picked by hand since: the screen that comes keeps what it has.
        panel.act(Action("wall.pick", "wh-abcd55-jpg"))
        host.desk.shown[1].path = old
        let sets = host.desk.sets.count
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        panel.screensSettle.flush()
        TestClock.advance(minutes: 180)
        #expect(host.desk.sets.count == sets)
    }

    @Test func aWallpaperThatMovesIsNotMistakenForThePictureMacOSNamesForIt() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeNet(WallpapersTab.services)
        // Another picture than the user's, though it can be read: what macOS names for every one that moves.
        let named = own(host, "stand-in.jpg")
        host.desk.standIn = named
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        #expect(panel.debugState()["cards"] as? Int == 9, "no picture on \"Yours\"")
        // It would be gone for good: the first click only says so.
        panel.act(Action("wall.pick", "wh-abcd33-jpg"))
        #expect(host.desk.sets.isEmpty)
        Draw.panel(panel, "wallpapers/moving")
        Draw.panel(panel, "wallpapers/moving-narrow", w: Draw.narrow.w)
        TestClock.advance(minutes: 1)
        inTurkish {
            panel.act(Action("wall.pick", "wh-abcd33-jpg"))
            Draw.panel(panel, "tr/wallpapers-moving-narrow", w: Draw.narrow.w)
        }
        #expect(host.desk.sets.isEmpty, "too late for a second one: it is a first again")
        panel.act(Action("wall.daily"))
        #expect(host.config.wallpapers.daily && host.desk.sets.count == 1, "the second does it, whichever")
        // "Yours" never puts the stand-in up.
        panel.act(Action("wall.pick", "yours"))
        #expect(host.desk.sets.count == 1 && host.desk.shown.first?.path != named)
        #expect(host.opened.last?.absoluteString.contains("Wallpaper-Settings") == true)
        #expect(host.popups.last?.title == "Choose your wallpaper again" && panel.debugState()["trouble"] == nil)
        panel.closed()
        panel.opened()
        #expect(panel.debugState()["cards"] as? Int == 9)
        // Another one of ours takes no second click.
        panel.act(Action("wall.pick", "wh-abcd55-jpg"))
        #expect(host.desk.sets.count == 2)
        panel.stop()
    }

    @Test func aScreenWithAnOrdinaryPictureGetsItBackThoughTheOtherHadOneThatMoves() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeNet(WallpapersTab.services)
        let mine = own(host)
        host.desk.shown.append(DeskSlot(screen: "2", path: "/System/Moving.heic"))
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        panel.act(Action("wall.pick", "wh-abcd33-jpg"))
        #expect(host.desk.sets.isEmpty, "one of the two would be gone")
        panel.act(Action("wall.pick", "wh-abcd33-jpg"))
        let ours = host.desk.shown.map(\.path)
        panel.act(Action("wall.pick", "yours"))
        #expect(host.desk.shown.map(\.path) == [mine, ours[1]] && host.opened.count == 1)
        #expect(host.popups.map(\.title) == ["Choose the wallpaper of Screen 2"], "it says for which screen")
        panel.stop()
    }

    @Test func theDesktopThatReportsTheOldPictureForAMomentIsWaitedFor() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeNet(WallpapersTab.services)
        let mine = own(host)
        // As macOS does: "done" at once, and the old picture reported a few times more.
        host.desk.lag = 3
        var pauses = 0
        host.services.work.pause = { _ in pauses += 1 }
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        panel.act(Action("wall.pick", "wh-abcd33-jpg"))
        #expect(panel.debugState()["trouble"] == nil, "it did take the picture, a moment later")
        #expect(panel.debugState()["current"] as? String == "wh-abcd33-jpg")
        #expect(host.desk.sets.count == 1)
        #expect(pauses >= 3)
        // Going back to the user's own waits the same way, and the ring moves to "Yours".
        panel.act(Action("wall.pick", "yours"))
        #expect(panel.debugState()["trouble"] == nil)
        #expect(panel.debugState()["current"] as? String == "yours")
        #expect(host.desk.shown.first?.path == mine)
        // One that is never reported is given up after five seconds' worth of looks, and said.
        host.desk.lag = 1_000_000
        pauses = 0
        panel.act(Action("wall.pick", "wh-abcd55-jpg"))
        #expect(panel.debugState()["trouble"] as? String == "macOS didn't take the picture")
        #expect(pauses == WallDesk.settleTries - 1)
        panel.stop()
    }

    @Test func whatGoesWrongIsSaidAndNothingIsChanged() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        var up = false
        var full: Data? = Data(repeating: 0x3C, count: 5000)
        host.fakeNet { url in
            guard up else { return nil }
            return url.hasPrefix("https://w.wallhaven.cc/full/") ? full : WallpapersTab.services(url)
        }
        let mine = own(host)
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        #expect(panel.debugState()["trouble"] as? String == "The picture service didn't answer")
        #expect(panel.debugState()["pictures"] as? Int == 0)
        var p = Draw.panel(panel, "wallpapers/offline")
        Draw.panel(panel, "wallpapers/offline-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/wallpapers-offline-narrow", w: Draw.narrow.w) }
        up = true
        #expect(Draw.click(panel, p, "wall.retry"))
        #expect(panel.debugState()["pictures"] as? Int == 9)
        #expect(panel.debugState()["trouble"] == nil)
        // The full picture comes back as a web page: it is no picture, and the desktop stays.
        p = Draw.panel(panel, "wallpapers/retried")
        #expect(Draw.click(panel, p, "wall.pick:wh-abcd11-jpg"))
        #expect(panel.debugState()["trouble"] as? String == "The picture service didn't answer")
        #expect(host.desk.sets.isEmpty)
        #expect(host.desk.shown.first?.path == mine)
        Draw.panel(panel, "wallpapers/no-picture")
        // macOS doesn't take it.
        full = landscapeJPEG(800, 600, hue: 200)
        host.desk.refuses = true
        panel.act(Action("wall.pick", "wh-abcd11-jpg"))
        #expect(panel.debugState()["trouble"] as? String == "macOS didn't take the picture")
        #expect(panel.debugState()["current"] as? String == "yours")
        Draw.panel(panel, "wallpapers/refused")
        Draw.panel(panel, "wallpapers/refused-narrow", w: Draw.narrow.w)
        host.desk.refuses = false
        panel.act(Action("wall.pick", "wh-abcd11-jpg"))
        #expect(panel.debugState()["trouble"] == nil)
        #expect(host.desk.sets.count == 1)
        // A file of what is kept that can't be read: nothing is changed, so the user's own is not forgotten.
        try Data("not json".utf8).write(to: folder(host).appendingPathComponent("kept.json"))
        panel.act(Action("wall.pick", "wh-abcd22-jpg"))
        #expect(panel.debugState()["trouble"] as? String == "Couldn't remember your own wallpaper, so nothing was changed")
        #expect(host.desk.sets.count == 1)
        panel.stop()
    }

    @Test func aNewPictureEveryDayGoesUpOnceADay() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        var firstToday = "abcd11"
        let net = host.fakeNet { url in
            // (One picture a day: which of several comes first turns with the days.)
            url.hasPrefix("https://wallhaven.cc/api/v1/search") ? WallpapersTab.wallhaven([firstToday]) : WallpapersTab.services(url)
        }
        let mine = own(host)
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        var p = Draw.panel(panel, "wallpapers/daily-off")
        #expect(host.desk.sets.isEmpty)
        // The round arrow switches it on for the section on view, and the first picture goes up.
        #expect(Draw.click(panel, p, "wall.section:space"))
        p = Draw.panel(panel, "wallpapers/space")
        #expect(Draw.click(panel, p, "wall.daily"))
        #expect(host.sets == ["wallpapers.section=\"space\"", "wallpapers.daily=true"])
        #expect(host.desk.sets.count == 1)
        #expect(host.desk.sets.last?.hasSuffix("/wh-abcd11-jpg_640x360.jpg") == true)
        #expect(panel.debugState()["daily"] as? String == "space")
        Draw.panel(panel, "wallpapers/daily-on")
        Draw.panel(panel, "wallpapers/daily-on-narrow", w: Draw.narrow.w)
        // Hours later on the same day: not again.
        TestClock.advance(minutes: 180)
        panel.configChanged()
        #expect(host.desk.sets.count == 1)
        // The user put their own picture back meanwhile: the same picture of the day is not forced on them again.
        host.desk.shown = [DeskSlot(screen: "1", path: mine)]
        TestClock.advance(minutes: 180)
        panel.configChanged()
        #expect(host.desk.sets.count == 1)
        panel.stop()
        // A restart on the same day: still not again.
        let again = WallpapersPanel(host: host)
        again.start()
        #expect(host.desk.sets.count == 1)
        // The next day there is another first picture: that one goes up, with the island closed.
        firstToday = "abcd22"
        net.forget()
        TestClock.advance(minutes: 24 * 60)
        #expect(host.desk.sets.count == 2)
        #expect(host.desk.sets.last?.hasSuffix("/wh-abcd22-jpg_640x360.jpg") == true)
        #expect(net.asked.count == 2, "the day's list and the one picture")
        // Switched off: no more.
        again.opened()
        again.act(Action("wall.section", "space"))
        again.act(Action("wall.daily"))
        #expect(host.sets.last == "wallpapers.daily=false")
        firstToday = "abcd33"
        TestClock.advance(minutes: 24 * 60)
        #expect(host.desk.sets.count == 2)
        again.stop()
    }

    @Test func oldPicturesAreTidiedButNeverTheOneOnTheDesktop() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeNet(WallpapersTab.services)
        _ = own(host)
        let dir = folder(host)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("small"), withIntermediateDirectories: true)
        for i in 0..<16 {
            let url = dir.appendingPathComponent("ps-\(100 + i)_640x360.jpg")
            try Data([1]).write(to: url)
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000_000 + Double(i) * 1000)], ofItemAtPath: url.path)
        }
        try Data([1]).write(to: dir.appendingPathComponent("small/ps-555.jpg"))
        try Data([1]).write(to: dir.appendingPathComponent("holiday.jpg"))
        // The oldest of them is on the desktop.
        host.desk.shown = [DeskSlot(screen: "1", path: dir.appendingPathComponent("ps-100_640x360.jpg").path)]
        let panel = WallpapersPanel(host: host)
        panel.start()
        panel.opened()
        let left = Set(try FileManager.default.contentsOfDirectory(atPath: dir.path))
        #expect(left.contains("ps-100_640x360.jpg"), "on the desktop")
        #expect(!left.contains("ps-101_640x360.jpg") && !left.contains("ps-103_640x360.jpg"))
        #expect(left.contains("ps-104_640x360.jpg") && left.contains("ps-115_640x360.jpg"), "the twelve newest")
        #expect(left.contains("holiday.jpg"), "what isn't ours is not touched")
        let small = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("small").path)
        #expect(!small.contains("ps-555.jpg") && small.count == 9)
        #expect(panel.debugState()["current"] as? String == "ps-100")
        panel.stop()
    }

    @Test func theStatesOfTheTabAreDrawn() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let panel = WallpapersPanel(host: host)
        let pictures = (0..<8).map { WallPicture(id: "ps-\($0)", title: "") }
        var cards: [WallPick: NSImage] = [.yours: NSImage(cgImage: landscape(320, 180, hue: 280, seed: 4), size: NSSize(width: 320, height: 180))]
        for (i, pic) in pictures.enumerated() where i != 5 {
            cards[.picture(pic.id)] = NSImage(cgImage: landscape(320, 180, hue: Double(i) * 47 + 20, seed: i), size: NSSize(width: 320, height: 180))
        }
        panel.pretend(.nature, pictures, current: .picture("ps-2"), cards: cards, changing: .picture("ps-4"))
        Draw.panel(panel, "wallpapers/changing")
        Draw.panel(panel, "wallpapers/changing-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "wallpapers/changing-light", theme: light)
        panel.pretend(.nature, pictures, current: .picture("ps-2"), cards: cards, changing: .picture("ps-4"), got: 0.44)
        #expect(Draw.panel(panel, "wallpapers/coming")?.edge?.value == 0.44)
        Draw.panel(panel, "wallpapers/coming-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "wallpapers/coming-light", theme: light)
        panel.pretend(.nature, [], current: nil, cards: [:], looking: true)
        Draw.panel(panel, "wallpapers/looking")
        inTurkish { Draw.panel(panel, "tr/wallpapers-looking-narrow", w: Draw.narrow.w) }
        panel.pretend(.minimal, pictures, current: .yours, cards: [:])
        Draw.panel(panel, "wallpapers/no-cards-yet")
        panel.pretend(.minimal, pictures, current: .yours, cards: cards, trouble: WallpaperJobs.noOwn)
        Draw.panel(panel, "wallpapers/no-own")
        Draw.panel(panel, "wallpapers/no-own-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/wallpapers-no-own-narrow", w: Draw.narrow.w) }
    }
}

@Suite struct PictureToolsTests {
    @Test func aPictureIsCutFromItsMiddleToExactlyTheSizeAsked() throws {
        let tall = landscapeJPEG(600, 900, hue: 10)
        let cut = try #require(PictureTools.cut(tall, to: PixelSize(640, 360)))
        #expect(WallSources.isPicture(cut))
        let source = try #require(CGImageSourceCreateWithData(cut as CFData, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(image.width == 640)
        #expect(image.height == 360)
        #expect(PictureTools.cut(Data("<html>".utf8), to: PixelSize(640, 360)) == nil)
        #expect(PictureTools.cut(tall, to: PixelSize(0, 360)) == nil)
        #expect(PictureTools.cut(tall, to: PixelSize(100_000, 100_000)) == nil)
    }

    @Test func aPictureOfTooManyPixelsIsRefusedBeforeItIsUnpacked() {
        // A small file can say it holds gigabytes of pixels: the size is read from its properties first.
        let small = landscapeJPEG(600, 900, hue: 10)
        #expect(PictureTools.cut(small, to: PixelSize(64, 36), mostPixels: 600 * 900) != nil)
        #expect(PictureTools.cut(small, to: PixelSize(64, 36), mostPixels: 600 * 900 - 1) == nil)
        #expect(PictureTools.mostPixels == 200_000_000)
    }

    @Test func aPicturesMainColourBecomesTheIslandsTheme() throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-colours-\(UUID().uuidString.prefix(6)).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        try landscapeJPEG(640, 360, hue: 215).write(to: url)
        let pixels = try #require(PictureTools.pixels(url))
        #expect(pixels.count == 64 * 64 * 4)
        let theme = WallColours.theme(of: pixels)
        #expect(theme.accent.b > theme.accent.r, "a blue picture gives a blue accent: \(theme.accent.hex)")
        #expect(WallColours.lightness(theme.tint) < 60)
        #expect(PictureTools.pixels(URL(fileURLWithPath: "/nowhere/at/all.jpg")) == nil)
    }
}
