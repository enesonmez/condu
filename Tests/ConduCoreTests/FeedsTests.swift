import Foundation
import Testing
@testable import ConduCore

/// Clock seconds of a day at 9:30.
private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9, _ min: Int = 30) -> Int {
    Day(year: y, month: m, day: d).number * 86_400 + h * 3600 + min * 60
}

private func ours(_ rule: String, _ first: Int, _ from: Int, _ to: Int) -> [Int] {
    guard let r = RepeatRule(rule) else {
        Issue.record("no rule: \(rule)")
        return []
    }
    var walk = Int.max
    return r.times(first: first, from: from, to: to, most: 100_000, walk: &walk) { $0 } ?? []
}

private func monthDay(_ t: Int) -> [Int] {
    let d = Day(number: WallClock.floorDiv(t, 86_400))
    return [d.month, d.day]
}

private func ymd(_ t: Int) -> String {
    Day(number: WallClock.floorDiv(t, 86_400)).description
}

@Suite struct RepeatRuleTests {
    @Test func theRulesCalendarsWriteGiveTheRightDays() {
        let from = at(2026, 1, 1), to = at(2026, 12, 31)
        func days(_ rule: String, _ first: Int) -> [[Int]] { ours(rule, first, from, to).map(monthDay) }
        #expect(days("FREQ=WEEKLY;BYDAY=MO,WE;COUNT=4", at(2026, 12, 7)) == [[12, 7], [12, 9], [12, 14], [12, 16]])
        #expect(days("FREQ=WEEKLY;INTERVAL=2;BYDAY=TU", at(2026, 12, 1)) == [[12, 1], [12, 15], [12, 29]])
        #expect(days("FREQ=MONTHLY;BYDAY=-1FR;UNTIL=20260430", at(2026, 1, 30)) == [[1, 30], [2, 27], [3, 27], [4, 24]])
        // No 31st in half of the months.
        #expect(days("FREQ=MONTHLY", at(2026, 1, 31)).count == 7)
        #expect(days("FREQ=MONTHLY;BYMONTHDAY=-1;COUNT=2", at(2026, 2, 1)) == [[2, 28], [3, 31]])
        // The last working day of the month.
        #expect(days("FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1;COUNT=2", at(2026, 1, 1)) == [[1, 30], [2, 27]])
        #expect(days("FREQ=YEARLY;BYMONTH=11;BYDAY=4TH", at(2020, 11, 26)) == [[11, 26]])
    }

    @Test func wrongRulesAndThoseItCannotFollowAreNone() {
        for rule in ["", "FREQ=SOMETIMES", "FREQ=HOURLY", "INTERVAL=2", "FREQ=DAILY;INTERVAL=0", "FREQ=WEEKLY;BYDAY=XX", "FREQ=WEEKLY;BYDAY=é",
                     "FREQ=YEARLY;BYWEEKNO=3", "FREQ=DAILY;BYHOUR=3", "FREQ=MONTHLY;BYMONTHDAY=0", "FREQ=DAILY;COUNT=x", "FREQ",
                     "FREQ=MONTHLY;BYMONTH=-1", "FREQ=DAILY;UNTIL=soon", "FREQ=WEEKLY;BYDAY=54MO", "FREQ=DAILY;INTERVAL=70000"] {
            #expect(RepeatRule(rule) == nil, "\(rule)")
        }
        for part in ["BYMONTHDAY=-9223372036854775808", "BYDAY=-9223372036854775808MO"] {
            #expect(RepeatRule("FREQ=MONTHLY;" + part) == nil, "\(part)")
        }
        #expect(RepeatRule(" freq=daily;interval=2 ") != nil, "small letters and spaces around are fine")
        #expect(RepeatRule("FREQ=DAILY;X-SOMETHING=1") != nil, "what it doesn't know and needn't is passed over")
    }

    /// The examples the standard itself gives (RFC 5545, 3.8.5.3), with the days it lists.
    @Test func theStandardsOwnExamplesComeOutAsItListsThem() {
        let far = at(2010, 1, 1)
        func list(_ rule: String, _ first: Int, _ n: Int = 100) -> [String] { Array(ours(rule, first, first, far).prefix(n)).map(ymd) }
        #expect(list("FREQ=MONTHLY;COUNT=10;BYDAY=1FR", at(1997, 9, 5))
            == ["1997-09-05", "1997-10-03", "1997-11-07", "1997-12-05", "1998-01-02", "1998-02-06", "1998-03-06", "1998-04-03", "1998-05-01", "1998-06-05"])
        #expect(list("FREQ=MONTHLY;INTERVAL=2;COUNT=10;BYDAY=1SU,-1SU", at(1997, 9, 7))
            == ["1997-09-07", "1997-09-28", "1997-11-02", "1997-11-30", "1998-01-04", "1998-01-25", "1998-03-01", "1998-03-29", "1998-05-03", "1998-05-31"])
        #expect(list("FREQ=YEARLY;BYDAY=20MO", at(1997, 5, 19), 3) == ["1997-05-19", "1998-05-18", "1999-05-17"])
        #expect(list("FREQ=MONTHLY;BYDAY=FR;BYMONTHDAY=13", at(1997, 9, 2), 5)
            == ["1998-02-13", "1998-03-13", "1998-11-13", "1999-08-13", "2000-10-13"])
        #expect(list("FREQ=MONTHLY;BYDAY=SA;BYMONTHDAY=7,8,9,10,11,12,13", at(1997, 9, 13), 5)
            == ["1997-09-13", "1997-10-11", "1997-11-08", "1997-12-13", "1998-01-10"])
        #expect(list("FREQ=YEARLY;INTERVAL=4;BYMONTH=11;BYDAY=TU;BYMONTHDAY=2,3,4,5,6,7,8", at(1996, 11, 5), 3)
            == ["1996-11-05", "2000-11-07", "2004-11-02"])
        #expect(list("FREQ=MONTHLY;COUNT=3;BYDAY=TU,WE,TH;BYSETPOS=3", at(1997, 9, 4)) == ["1997-09-04", "1997-10-07", "1997-11-06"])
        #expect(list("FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-2", at(1997, 9, 29), 5)
            == ["1997-09-29", "1997-10-30", "1997-11-27", "1997-12-30", "1998-01-29"])
        #expect(list("FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=MO", at(1997, 8, 5)) == ["1997-08-05", "1997-08-10", "1997-08-19", "1997-08-24"])
        #expect(list("FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=SU", at(1997, 8, 5)) == ["1997-08-05", "1997-08-17", "1997-08-19", "1997-08-31"])
        #expect(list("FREQ=YEARLY;INTERVAL=3;COUNT=10;BYYEARDAY=1,100,200", at(1997, 1, 1))
            == ["1997-01-01", "1997-04-10", "1997-07-19", "2000-01-01", "2000-04-09", "2000-07-18", "2003-01-01", "2003-04-10", "2003-07-19", "2006-01-01"])
        #expect(list("FREQ=MONTHLY;BYMONTHDAY=-3", at(1997, 9, 28), 6)
            == ["1997-09-28", "1997-10-29", "1997-11-28", "1997-12-29", "1998-01-29", "1998-02-26"])
        #expect(list("FREQ=MONTHLY;COUNT=10;BYMONTHDAY=1,-1", at(1997, 9, 30))
            == ["1997-09-30", "1997-10-01", "1997-10-31", "1997-11-01", "1997-11-30", "1997-12-01", "1997-12-31", "1998-01-01", "1998-01-31", "1998-02-01"])
        #expect(list("FREQ=DAILY;INTERVAL=10;COUNT=5", at(1997, 9, 2)) == ["1997-09-02", "1997-09-12", "1997-09-22", "1997-10-02", "1997-10-12"])
        #expect(list("FREQ=YEARLY;COUNT=10;BYMONTH=6,7", at(1997, 6, 10))
            == ["1997-06-10", "1997-07-10", "1998-06-10", "1998-07-10", "1999-06-10", "1999-07-10", "2000-06-10", "2000-07-10", "2001-06-10", "2001-07-10"])
        #expect(list("FREQ=WEEKLY;UNTIL=19971007T000000Z;WKST=SU;BYDAY=TU,TH", at(1997, 9, 2))
            == ["1997-09-02", "1997-09-04", "1997-09-09", "1997-09-11", "1997-09-16", "1997-09-18", "1997-09-23", "1997-09-25", "1997-09-30", "1997-10-02"])
    }

    @Test func aCountIsCountedFromTheFirstTimeAndAnUntilInUTCIsAskedOfTheZone() {
        // Five times in all, three of them before the window.
        let got = ours("FREQ=DAILY;COUNT=5", at(2026, 3, 1), at(2026, 3, 4), at(2026, 12, 31))
        #expect(got.map(monthDay) == [[3, 4], [3, 5]])
        // The clock is two hours ahead of UTC: 9:30 there is 7:30 UTC.
        let rule = RepeatRule("FREQ=DAILY;UNTIL=20260303T073000Z")
        var walk = Int.max
        let times = rule?.times(first: at(2026, 3, 1), from: 0, to: at(2026, 12, 31), most: 100, walk: &walk) { $0 - 7200 } ?? []
        #expect(times.map(monthDay) == [[3, 1], [3, 2], [3, 3]])
        #expect(rule?.until == .utc(at(2026, 3, 3, 7, 30)))
        // No more than asked for.
        let daily = RepeatRule("FREQ=DAILY")?.times(first: at(2026, 1, 1), from: 0, to: at(2030, 1, 1), most: 7, walk: &walk) { $0 }
        #expect(daily?.count == 7)
    }

    // MARK: A second, slow way to the same answer

    private struct Info {
        var y: Int, m: Int, d: Int, wd: Int, yday: Int, mlen: Int, ylen: Int
    }

    /// Every day from 2018 to 2030 as Foundation's calendar sees it, by its number.
    private static let table: [Int: Info] = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        var out: [Int: Info] = [:]
        var date = cal.date(from: DateComponents(year: 2018, month: 1, day: 1))!
        let end = cal.date(from: DateComponents(year: 2031, month: 1, day: 1))!
        while date < end {
            let c = cal.dateComponents([.year, .month, .day, .weekday], from: date)
            let info = Info(y: c.year!, m: c.month!, d: c.day!, wd: (c.weekday! + 5) % 7, yday: cal.ordinality(of: .day, in: .year, for: date)!,
                            mlen: cal.range(of: .day, in: .month, for: date)!.count, ylen: cal.range(of: .day, in: .year, for: date)!.count)
            out[Int(date.timeIntervalSince1970) / 86_400] = info
            date = cal.date(byAdding: .day, value: 1, to: date)!
        }
        return out
    }()

    /// Asks every single day whether the rule takes it.
    private static func slowly(_ rule: String, _ first: Int, _ from: Int, _ to: Int) -> [Int] {
        var part: [String: String] = [:]
        for p in rule.split(separator: ";") {
            let kv = p.split(separator: "=")
            part[String(kv[0])] = String(kv[1])
        }
        let names = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
        let freq = part["FREQ"]!, interval = Int(part["INTERVAL"] ?? "1")!
        var count = part["COUNT"].map { Int($0)! }
        let until: Int? = part["UNTIL"].map { u in
            let s = Array(u)
            func n(_ a: Int, _ b: Int) -> Int { Int(String(s[a..<b]))! }
            return Day(year: n(0, 4), month: n(4, 6), day: n(6, 8)).number * 86_400 + n(9, 11) * 3600 + n(11, 13) * 60 + n(13, 15)
        }
        let weekStart = names.firstIndex(of: part["WKST"] ?? "MO")!
        let months = part["BYMONTH"]?.split(separator: ",").map { Int($0)! } ?? []
        let monthDays = part["BYMONTHDAY"]?.split(separator: ",").map { Int($0)! } ?? []
        let yearDays = part["BYYEARDAY"]?.split(separator: ",").map { Int($0)! } ?? []
        let places = part["BYSETPOS"]?.split(separator: ",").map { Int($0)! } ?? []
        let weekdays: [(Int, Int)] = part["BYDAY"]?.split(separator: ",").map { d in
            (Int(d.dropLast(2)) ?? 0, names.firstIndex(of: String(d.suffix(2)))!)
        } ?? []
        let firstDay = first / 86_400, time = first % 86_400
        let f = table[firstDay]!
        let plain = weekdays.isEmpty && monthDays.isEmpty && yearDays.isEmpty

        func period(_ n: Int, _ i: Info) -> Int {
            switch freq {
            case "DAILY": return n - firstDay
            case "WEEKLY": return ((n - (i.wd - weekStart + 7) % 7) - (firstDay - (f.wd - weekStart + 7) % 7)) / 7
            case "MONTHLY": return (i.y * 12 + i.m) - (f.y * 12 + f.m)
            default: return i.y - f.y
            }
        }
        func takes(_ i: Info) -> Bool {
            if !months.isEmpty, !months.contains(i.m) { return false }
            if plain {
                switch freq {
                case "YEARLY": return (months.isEmpty ? i.m == f.m : true) && i.d == f.d
                case "MONTHLY": return i.d == f.d
                case "WEEKLY": return i.wd == f.wd
                default: return true
                }
            }
            if !monthDays.isEmpty, !monthDays.contains(i.d), !monthDays.contains(i.d - i.mlen - 1) { return false }
            if !yearDays.isEmpty, !yearDays.contains(i.yday), !yearDays.contains(i.yday - i.ylen - 1) { return false }
            if weekdays.isEmpty { return true }
            return weekdays.contains { n, w in
                guard w == i.wd else { return false }
                if n == 0 || freq == "DAILY" || freq == "WEEKLY" { return true }
                let (pos, len) = freq == "YEARLY" && months.isEmpty ? (i.yday, i.ylen) : (i.d, i.mlen)
                // The nth from the front has n-1 whole weeks before it; from the back, after it.
                return n > 0 ? (pos - 1) / 7 == n - 1 : (len - pos) / 7 == -n - 1
            }
        }

        // The days taken, period by period; past the end, so the last period is whole.
        var groups: [(key: Int, days: [Int])] = []
        let start = freq == "WEEKLY" ? firstDay : Day(year: f.y, month: 1, day: 1).number
        var n = start
        while n <= to / 86_400 + 400, let i = table[n] {
            let k = period(n, i)
            if k >= 0, k % interval == 0, takes(i) {
                if groups.last?.key == k { groups[groups.count - 1].days.append(n) } else { groups.append((k, [n])) }
            }
            n += 1
        }
        var out: [Int] = []
        for g in groups {
            for (idx, day) in g.days.enumerated() {
                if !places.isEmpty, !places.contains(idx + 1), !places.contains(idx - g.days.count) { continue }
                let t = day * 86_400 + time
                if t < first { continue }
                if let u = until, t > u { return out }
                if t > to || count == 0 { return out }
                if let c = count { count = c - 1 }
                if t >= from { out.append(t) }
            }
        }
        return out
    }

    /// Thousands of made-up rules: the same days both ways.
    @Test func everyRuleGivesWhatAskingEveryDayGives() {
        var seed: UInt32 = 0x2545_F491
        func pick(_ n: UInt32) -> Int {
            seed ^= seed << 13
            seed ^= seed >> 17
            seed ^= seed << 5
            return Int(seed % n)
        }
        let dayNames = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
        var compared = 0, withTimes = 0
        for _ in 0..<4000 {
            let first = at(2018 + pick(10), 1 + pick(12), 1 + pick(28)) + pick(4) * 86_400
            let freq = ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"][pick(4)]
            var rule = "FREQ=\(freq);INTERVAL=\(1 + pick(4))"
            switch pick(4) {
            case 0: rule += ";COUNT=\(1 + pick(40))"
            case 1:
                let u = Day(year: 2026 + pick(3), month: 1 + pick(12), day: 1 + pick(28))
                rule += String(format: ";UNTIL=%04d%02d%02dT093000Z", u.year, u.month, u.day)
            default: break
            }
            if pick(3) == 0 { rule += ";BYMONTH=\(1 + pick(6)),\(7 + pick(6))" }
            var by = false
            switch pick(5) {
            case 0, 1:
                let nth = (freq == "MONTHLY" || freq == "YEARLY") && pick(2) == 0
                let n = nth ? ["1", "2", "-1", "-2", "4"][pick(5)] : ""
                let d = pick(6)
                rule += ";BYDAY=\(n)\(dayNames[d]),\(n)\(dayNames[d + 1])"
                by = true
            case 2 where freq != "WEEKLY":
                rule += ";BYMONTHDAY=\(1 + pick(31)),\(-1 - pick(5))"
                by = true
            case 3 where freq == "YEARLY":
                rule += ";BYYEARDAY=\(1 + pick(365)),-1"
                by = true
            default: break
            }
            if by, freq != "DAILY", pick(3) == 0 { rule += ";BYSETPOS=\(["1", "-1", "2"][pick(3)])" }
            if pick(3) == 0 { rule += ";WKST=SU" }
            let from = at(2026, 1 + pick(12), 1), to = at(2028, 1 + pick(12), 28)
            let want = RepeatRuleTests.slowly(rule, first, from, to)
            let got = ours(rule, first, from, to)
            if got != want {
                Issue.record("\(rule) from \(ymd(first)): \(got.prefix(6).map(ymd)) (\(got.count)) but asking every day gives \(want.prefix(6).map(ymd)) (\(want.count))")
                return
            }
            compared += 1
            if !want.isEmpty { withTimes += 1 }
        }
        #expect(compared == 4000)
        #expect(withTimes > 2500, "\(withTimes) rules gave any time at all")
    }
}

@Suite struct ZonesTests {
    @Test func unknownZonesAreNoZones() {
        for name in ["", "Nowhere", "York", "Standard Time", "Europe/Nowhere", String(repeating: "x", count: 80)] {
            #expect(Zones.usual(name) == nil, "\(name)")
            #expect(Zones.named(name) == nil, "\(name)")
        }
        #expect(Zones.windows("Nowhere Standard Time") == nil)
        #expect(Zones.usual("Asia/Kolkata") == Zones.usual("Asia/Kolkata"))
        #expect(Zones.named("/mozilla.org/20050126_1/Europe/Berlin")?.identifier == "Europe/Berlin")
        #expect(Zones.named("India Standard Time")?.identifier == "Asia/Kolkata")
        // As Outlook writes them.
        #expect(Zones.named("tzone://Microsoft/Utc")?.secondsFromGMT() == 0)
        #expect(Zones.named("tzone://Microsoft/India Standard Time")?.identifier == "Asia/Kolkata")
        #expect(Zones.named("tzone://Microsoft/Custom") == nil)
    }

    @Test func aPathOfAnyLengthBeforeAZonesNameIsPassedOverAtOnce() {
        for name in TimeZone.knownTimeZoneIdentifiers + ["America/Argentina/ComodRivadavia"] {
            #expect(Zones.named("/mozilla.org/20050126_1/" + name)?.identifier == TimeZone(identifier: name)?.identifier, "\(name)")
        }
        // Every part of the path was looked at with all that follows it: 10 seconds for this one.
        let began = Date()
        #expect(Zones.named(String(repeating: "/", count: 200_000)) == nil)
        #expect(Zones.named(String(repeating: "a/", count: 100_000) + "Europe/Berlin")?.identifier == "Europe/Berlin")
        #expect(Date().timeIntervalSince(began) < 3)
    }

    @Test func everyWindowsNameLeadsToAZoneThisMacKnows() {
        #expect(Zones.windowsNames.count > 120)
        for (windows, usual) in Zones.windowsNames {
            #expect(TimeZone(identifier: usual) != nil, "\(windows) → \(usual)")
        }
        // A few whose offsets are known by heart (in January).
        let january = Day(year: 2026, month: 1, day: 15).number * 86_400
        let ahead: [String: Int] = ["Pacific Standard Time": -8, "Eastern Standard Time": -5, "GMT Standard Time": 0, "W. Europe Standard Time": 1,
                                    "Turkey Standard Time": 3, "China Standard Time": 8, "Tokyo Standard Time": 9, "AUS Eastern Standard Time": 11]
        for (name, hours) in ahead {
            let zone = Zones.windows(name)
            #expect(zone.map { Zones.clock(utc: january, in: $0) - january } == hours * 3600, "\(name)")
        }
    }

    /// The hours clocks change at, every night of a year, against Foundation's calendar.
    @Test func clockTimesAgreeWithTheCalendarOfTheMac() {
        let names = ["America/New_York", "Europe/Berlin", "Asia/Kolkata", "Australia/Sydney", "America/Sao_Paulo", "Asia/Tokyo", "Europe/London",
                     "Pacific/Auckland", "America/Los_Angeles", "Asia/Kathmandu"]
        let first = Day(year: 2026, month: 1, day: 1).number * 86_400 + 30 * 60
        for name in names {
            guard let zone = Zones.usual(name) else {
                Issue.record("\(name) is not known")
                continue
            }
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = zone
            var utc = Calendar(identifier: .gregorian)
            utc.timeZone = TimeZone(identifier: "UTC")!
            for night in 0..<365 {
                for h in 0..<5 {
                    let at = first + night * 86_400 + h * 3600
                    // What the zone's clocks show at the instant `at`.
                    let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: TimeInterval(at)))
                    let shown = Day(year: c.year!, month: c.month!, day: c.day!).number * 86_400 + c.hour! * 3600 + c.minute! * 60
                    #expect(Zones.clock(utc: at, in: zone) == shown, "\(name) \(at)")
                    // And back: the instant the clocks show what a clock in UTC shows at `at`.
                    let w = utc.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: TimeInterval(at)))
                    let got = Zones.utc(clock: at, in: zone)
                    #expect(got != nil, "\(name) \(at)")
                    guard let instant = got else { continue }
                    // Either the clocks show just that then, or they skipped it and show an hour more.
                    let back = Zones.clock(utc: instant, in: zone)
                    #expect(back == at || back == at + 3600, "\(name) \(at)")
                    if back == at {
                        // The first time of two: an hour earlier the clocks did not show it.
                        #expect(Zones.clock(utc: instant - 3600, in: zone) != at, "\(name) \(at)")
                        let want = cal.date(from: DateComponents(year: w.year, month: w.month, day: w.day, hour: w.hour, minute: w.minute))
                        #expect(want.map { Int($0.timeIntervalSince1970) } == instant, "\(name) \(at)")
                    }
                }
            }
        }
    }
}

private let dayMin = 24 * 60

private func day(_ y: Int, _ m: Int, _ d: Int) -> Int {
    Day(year: y, month: m, day: d).number * dayMin
}

private func cal(_ events: String) -> String {
    "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Test//EN\r\n\(events)END:VCALENDAR\r\n"
}

private let utcIsLocal: ICS.Local = { $0 }

private func all(_ text: String) -> [CalEvent] {
    ICS.read(ICS.unfold(text.utf8), from: day(2026, 1, 1), to: day(2027, 12, 31), local: utcIsLocal) ?? []
}

@Suite struct ICSTests {
    @Test func aWebPageIsNoCalendar() {
        #expect(ICS.read(ICS.unfold("<!DOCTYPE html><html>Sign in</html>".utf8), from: 0, to: dayMin, local: utcIsLocal) == nil)
        #expect(ICS.read(ICS.unfold("".utf8), from: 0, to: dayMin, local: utcIsLocal) == nil)
        #expect(ICS.read(ICS.unfold(cal("").utf8), from: 0, to: dayMin, local: utcIsLocal) == [])
        #expect(ICS.read(ICS.unfold(("\u{feff}" + cal("")).utf8), from: 0, to: dayMin, local: utcIsLocal) == [], "a mark at the very start is passed over")
    }

    @Test func theCalendarSaysItsName() {
        #expect(ICS.name(ICS.unfold(cal("X-WR-CALNAME:Work\r\n").utf8)) == "Work")
        #expect(ICS.name(ICS.unfold(cal("X-WR-CALNAME: \r\n").utf8)) == nil)
        #expect(ICS.name(ICS.unfold(cal("").utf8)) == nil)
        #expect(ICS.name(ICS.unfold(cal("X-WR-CALNAME:\(String(repeating: "n", count: 90))\r\n").utf8))?.count == 40)
    }

    @Test func aMeetingComesOutInLocalTime() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Stand-up\r\nDTSTART:20261210T093000Z\r\nDTEND:20261210T100000Z\r\nEND:VEVENT\r\n"))
        #expect(e == [CalEvent(title: "Stand-up", start: day(2026, 12, 10) + 9 * 60 + 30, end: day(2026, 12, 10) + 10 * 60, allDay: false)])
        // In India it is five and a half hours later.
        let ist: ICS.Local = { $0 + 330 * 60 }
        let there = ICS.read(ICS.unfold(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART:20261210T093000Z\r\nEND:VEVENT\r\n").utf8), from: 0, to: day(2030, 1, 1), local: ist)
        #expect(there?.first?.start == day(2026, 12, 10) + 15 * 60)
    }

    @Test func aZonedTimeIsTurnedIntoLocalTime() {
        // 9:00 in New York in winter is 14:00 UTC.
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART;TZID=America/New_York:20261210T090000\r\nDTEND;TZID=America/New_York:20261210T093000\r\nEND:VEVENT\r\n"))
        #expect(e.first?.start == day(2026, 12, 10) + 14 * 60)
        #expect(e.first?.end == day(2026, 12, 10) + 14 * 60 + 30)
    }

    @Test func outlooksWindowsZoneNamesAreUnderstood() {
        // 9:00 in India is 3:30 UTC.
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART;TZID=India Standard Time:20261210T090000\r\nEND:VEVENT\r\n"))
        #expect(e.first?.start == day(2026, 12, 10) + 3 * 60 + 30)
        let quoted = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART;TZID=\"W. Europe Standard Time\":20261210T090000\r\nEND:VEVENT\r\n"))
        #expect(quoted.first?.start == day(2026, 12, 10) + 8 * 60)
    }

    @Test func aTimeWithoutAZoneAndAnUnknownZoneStayAsWritten() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART:20261210T090000\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:b\r\nSUMMARY:y\r\nDTSTART;TZID=Nowhere Standard Time:20261211T090000\r\nEND:VEVENT\r\n"))
        #expect(e.map { $0.start } == [day(2026, 12, 10) + 9 * 60, day(2026, 12, 11) + 9 * 60])
    }

    @Test func anAllDayEventTakesItsDay() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Holiday\r\nDTSTART;VALUE=DATE:20261225\r\nEND:VEVENT\r\n"))
        #expect(e == [CalEvent(title: "Holiday", start: day(2026, 12, 25), end: day(2026, 12, 26), allDay: true)])
        let two = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Trip\r\nDTSTART;VALUE=DATE:20261224\r\nDTEND;VALUE=DATE:20261226\r\nEND:VEVENT\r\n"))
        #expect(two.first?.start == day(2026, 12, 24))
        #expect(two.first?.end == day(2026, 12, 26))
    }

    @Test func anAllDayEventKeepsItsDayInEveryZone() throws {
        let lines = ICS.unfold(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Holiday\r\nDTSTART;VALUE=DATE:20261225\r\nEND:VEVENT\r\n").utf8)
        for name in ["America/Los_Angeles", "Asia/Kolkata"] {
            let zone = try #require(TimeZone(identifier: name))
            let e = ICS.read(lines, from: day(2026, 12, 1), to: day(2027, 1, 1), local: ICS.local(in: zone))
            #expect(e == [CalEvent(title: "Holiday", start: day(2026, 12, 25), end: day(2026, 12, 26), allDay: true)], "\(name)")
        }
    }

    @Test func aWeeklyEventRepeatsWithoutItsSkippedWeek() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:w\r\nSUMMARY:Gym\r\nDTSTART:20261201T180000Z\r\nDTEND:20261201T190000Z\r\nRRULE:FREQ=WEEKLY;COUNT=4\r\nEXDATE:20261208T180000Z\r\nEND:VEVENT\r\n"))
        #expect(e.map { $0.start } == [1, 15, 22].map { day(2026, 12, $0) + 18 * 60 })
        #expect(e.allSatisfy { $0.end - $0.start == 60 && $0.title == "Gym" })
    }

    @Test func aSkippedDayWrittenWithoutATimeTakesOutThatDay() {
        // 1:30 in Berlin is still the day before in UTC: the day is the event's own.
        for start in ["DTSTART;TZID=Europe/Berlin:20261201T013000", "DTSTART;VALUE=DATE:20261201"] {
            let e = all(cal("BEGIN:VEVENT\r\nUID:w\r\n\(start)\r\nRRULE:FREQ=WEEKLY;COUNT=3\r\nEXDATE;VALUE=DATE:20261208,20261209\r\nEND:VEVENT\r\n"))
            #expect(e.count == 2 && e.allSatisfy { ![7, 8].contains(WallClock.day(of: $0.start).day) }, "\(start)")
        }
    }

    @Test func aRepeatingAllDayEventAndOneWithoutEndStayInTheWindow() {
        let birthday = all(cal("BEGIN:VEVENT\r\nUID:b\r\nSUMMARY:Birthday\r\nDTSTART;VALUE=DATE:20200310\r\nRRULE:FREQ=YEARLY\r\nEND:VEVENT\r\n"))
        #expect(birthday.map { $0.start } == [day(2026, 3, 10), day(2027, 3, 10)])
        #expect(birthday.allSatisfy { $0.allDay })
        let daily = all(cal("BEGIN:VEVENT\r\nUID:d\r\nSUMMARY:x\r\nDTSTART:20261230T080000Z\r\nRRULE:FREQ=DAILY;UNTIL=20270102T080000Z\r\nEND:VEVENT\r\n"))
        #expect(daily.count == 4)
    }

    @Test func aMovedTimeOfARepeatingEventReplacesThePlannedOne() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:m\r\nSUMMARY:Sync\r\nDTSTART:20261201T100000Z\r\nRRULE:FREQ=DAILY;COUNT=3\r\nEND:VEVENT\r\n"
                + "BEGIN:VEVENT\r\nUID:m\r\nRECURRENCE-ID:20261202T100000Z\r\nSUMMARY:Sync (moved)\r\nDTSTART:20261202T150000Z\r\nEND:VEVENT\r\n"))
        #expect(e.map { $0.start } == [day(2026, 12, 1) + 600, day(2026, 12, 2) + 900, day(2026, 12, 3) + 600])
        #expect(e.map { $0.title } == ["Sync", "Sync (moved)", "Sync"])
    }

    @Test func aCancelledTimeOfARepeatingEventIsLeftOut() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:m\r\nSUMMARY:Sync\r\nDTSTART:20261201T100000Z\r\nRRULE:FREQ=DAILY;COUNT=3\r\nEND:VEVENT\r\n"
                + "BEGIN:VEVENT\r\nUID:m\r\nRECURRENCE-ID:20261202T100000Z\r\nSTATUS:CANCELLED\r\nSUMMARY:Sync\r\nDTSTART:20261202T100000Z\r\nEND:VEVENT\r\n"))
        #expect(e.map { $0.start } == [1, 3].map { day(2026, 12, $0) + 600 })
    }

    @Test func cancelledEventsAreLeftOutAndTextIsUnescapedAndUnfolded() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:c\r\nSTATUS:CANCELLED\r\nSUMMARY:Gone\r\nDTSTART:20261210T090000Z\r\nEND:VEVENT\r\n"
                + "BEGIN:VEVENT\r\nUID:t\r\nSUMMARY:Lunch\\, with Sam\\; then a ve\r\n ry long walk\r\nDTSTART:20261210T120000Z\r\nEND:VEVENT\r\n"))
        #expect(e.count == 1)
        #expect(e.first?.title == "Lunch, with Sam; then a very long walk")
        // Lines that end in a bare line feed, and a letter cut in two by the fold.
        let bare = all("BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Caf\u{c3}\n \u{a9} at noon\nDTSTART:20261210T120000Z\nEND:VEVENT\nEND:VCALENDAR\n")
        #expect(bare.count == 1)
        let folded = Data("BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nSUMMARY:Caf".utf8) + Data([0xC3, 0x0D, 0x0A, 0x20, 0xA9])
            + Data(" at noon\r\nDTSTART:20261210T120000Z\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n".utf8)
        let read = try? Feeds.read(folded, today: Day(year: 2026, month: 12, day: 10), local: utcIsLocal).get()
        #expect(read?.events.first?.title == "Café at noon")
    }

    @Test func aLongTitleIsKeptWhole() {
        let long = String(repeating: "Quarterly planning, ", count: 20)
        let e = all(cal("BEGIN:VEVENT\r\nUID:l\r\nSUMMARY:\(long.replacingOccurrences(of: ",", with: "\\,"))\r\nDTSTART:20261210T120000Z\r\nEND:VEVENT\r\n"))
        #expect(long.count > 200)
        #expect(e.first?.title == long)
    }

    @Test func aDurationGivesTheEndAndANamelessEventHasATitle() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nDTSTART:20261210T090000Z\r\nDURATION:PT1H30M\r\nEND:VEVENT\r\n"))
        #expect(e.first.map { $0.end - $0.start } == 90)
        #expect(e.first?.title == "Busy")
        #expect(ICS.duration("P1D") == dayMin)
        #expect(ICS.duration("P1W") == 7 * dayMin)
        #expect(ICS.duration("+PT15M") == 15)
        #expect(ICS.duration("PT30S") == 0)
        #expect(ICS.duration("1H") == nil)
        #expect(ICS.duration("P1X") == nil)
        let named = ICS.read(ICS.unfold(cal("BEGIN:VEVENT\r\nDTSTART:20261210T090000Z\r\nEND:VEVENT\r\n").utf8), from: 0, to: day(2030, 1, 1), local: utcIsLocal, nameless: "Meşgul")
        #expect(named?.first?.title == "Meşgul")
    }

    @Test func farOffDatesAndHugeNumbersAreLeftOutWithoutHarm() {
        let ist: ICS.Local = { $0 + 330 * 60 }
        let odd = cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:never ends\r\nDTSTART:99991231T235959Z\r\nEND:VEVENT\r\n"
            + "BEGIN:VEVENT\r\nUID:b\r\nSUMMARY:ancient\r\nDTSTART:00010101T000000Z\r\nEND:VEVENT\r\n"
            + "BEGIN:VEVENT\r\nUID:c\r\nSUMMARY:long\r\nDTSTART:20261210T090000Z\r\nDURATION:P99999999999999999W\r\nEND:VEVENT\r\n"
            + "BEGIN:VEVENT\r\nUID:d\r\nRECURRENCE-ID:99991231T235959Z\r\nSUMMARY:x\r\nDTSTART:20261211T090000Z\r\nEND:VEVENT\r\n"
            + "BEGIN:VEVENT\r\nUID:e\r\nSUMMARY:no such day\r\nDTSTART:20260230T090000Z\r\nEND:VEVENT\r\n")
        let e = ICS.read(ICS.unfold(odd.utf8), from: 0, to: day(2030, 1, 1), local: ist) ?? []
        #expect(e.map { $0.title } == ["long", "x"])
    }

    @Test func rulesMoreOftenThanDailyShowTheEventOnce() {
        let old = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART:20200101T090000Z\r\nRRULE:FREQ=MINUTELY\r\nEND:VEVENT\r\n"))
        #expect(old.isEmpty, "its one time was in 2020")
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART:20261210T090000Z\r\nRRULE:FREQ=HOURLY;COUNT=5\r\nEND:VEVENT\r\n"))
        #expect(e.count == 1)
    }

    @Test func eventsWithoutAnIdAreNotTakenForMovedOnes() {
        let e = all(cal("BEGIN:VEVENT\r\nSUMMARY:mine\r\nDTSTART:20261210T090000Z\r\nEND:VEVENT\r\n"
                + "BEGIN:VEVENT\r\nRECURRENCE-ID:20261210T090000Z\r\nSUMMARY:moved\r\nDTSTART:20261210T150000Z\r\nEND:VEVENT\r\n"))
        #expect(e.count == 2)
    }

    @Test func aTimeTheClockSkipsAndAMozillaZoneStillShow() {
        // New York skipped 2:30 on 8 March 2026: it is 3:30 then, 7:30 UTC.
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART;TZID=America/New_York:20260308T023000\r\nEND:VEVENT\r\n"))
        #expect(e.first?.start == day(2026, 3, 8) + 7 * 60 + 30)
        let m = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART;TZID=/mozilla.org/20050126_1/America/New_York:20261210T090000\r\nEND:VEVENT\r\n"))
        #expect(m.first?.start == day(2026, 12, 10) + 14 * 60)
    }

    @Test func aWeeklyMeetingInAnotherZoneKeepsItsHourThereThroughTheClockChange() {
        // Every Monday 9:00 in New York: 14:00 UTC in winter, 13:00 once their clocks go forward.
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART;TZID=America/New_York:20260302T090000\r\nRRULE:FREQ=WEEKLY;COUNT=3\r\n"
                + "EXDATE;TZID=America/New_York:20260309T090000\r\nEND:VEVENT\r\n"))
        #expect(e.map { $0.start } == [day(2026, 3, 2) + 14 * 60, day(2026, 3, 16) + 13 * 60])
    }

    @Test func theEventCountIsBoundedAndFullTitlesAreKept() {
        var many = ""
        for i in 0..<(ICS.mostEvents + 50) {
            many += String(format: "BEGIN:VEVENT\r\nUID:%d\r\nSUMMARY:x\r\nDTSTART:20261210T%02d%02d00Z\r\nEND:VEVENT\r\n", i, (i / 60) % 24, i % 60)
        }
        #expect(all(cal(many)).count == ICS.mostEvents)
        var often = ""
        for i in 0..<30 {
            often += String(format: "BEGIN:VEVENT\r\nUID:%d\r\nSUMMARY:x\r\nDTSTART:20260101T0900%02dZ\r\nRRULE:FREQ=MINUTELY\r\nEND:VEVENT\r\n", i, i)
        }
        #expect(all(cal(often)).count <= ICS.mostEvents)
        let long = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:\(String(repeating: "y", count: 5000))\r\nDTSTART:20261210T090000Z\r\nEND:VEVENT\r\n"))
        #expect(long.first?.title.count == 5000)
    }

    @Test func rulesThatNeverMatchDoNotKeepTheMacCounting() {
        func event(_ i: Int, _ first: String, _ rule: String) -> String {
            "BEGIN:VEVENT\r\nUID:\(i)\r\nSUMMARY:e\(i)\r\nDTSTART:\(first)T090000Z\r\nRRULE:\(rule)\r\nEND:VEVENT\r\n"
        }
        let today = day(2026, 12, 10)
        func shown(_ text: String, walk: Int = ICS.mostWalk) -> [String: Int] {
            let e = ICS.read(ICS.unfold(cal(text).utf8), from: today, to: today + 30 * dayMin, local: utcIsLocal, walk: walk) ?? []
            return Dictionary(grouping: e) { $0.title }.mapValues { $0.count }
        }
        // 30 February, counted from 1900: about 46,000 days gone through for each.
        let never = event(0, "19000101", "FREQ=DAILY;COUNT=99999999;BYMONTH=2;BYMONTHDAY=30")
        let counted = event(1, "20100101", "FREQ=DAILY;COUNT=6500"), endless = event(2, "20100101", "FREQ=DAILY")
        #expect(shown(never + counted + endless, walk: 60_000) == ["e1": 30, "e2": 30])
        #expect(shown(never + never + counted + endless, walk: 60_000) == ["e2": 30], "the days are up: what must be counted isn't followed, the rest is")

        // What real calendars hold is far from the limit.
        let real = event(3, "19501215", "FREQ=YEARLY") + event(4, "20150105", "FREQ=WEEKLY;UNTIL=20301231T000000Z")
            + event(5, "19501215", "FREQ=YEARLY;COUNT=100") + event(6, "20200229", "FREQ=YEARLY") + event(7, "20150107", "FREQ=WEEKLY;COUNT=5")
        #expect(shown((0..<20).map { _ in counted + real }.joined()) == ["e1": 600, "e3": 20, "e4": 80, "e5": 20])
    }

    @Test func aRuleTooLongToBeOneShowsTheEventOnce() {
        // Asked of every day, a list of 100,000 numbers took 4 seconds.
        let list = Array(repeating: "10", count: 1000).joined(separator: ",")
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART:20261210T090000Z\r\nRRULE:FREQ=MONTHLY;BYMONTHDAY=\(list)\r\nEND:VEVENT\r\n"))
        #expect(e.count == 1)
        let everyDay = (1...366).map(String.init).joined(separator: ",")
        #expect(RepeatRule("FREQ=YEARLY;BYYEARDAY=" + everyDay) != nil)
    }

    @Test func aBrokenRuleStillShowsTheEventOnce() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:x\r\nDTSTART:20261210T090000Z\r\nRRULE:FREQ=SOMETIMES\r\nEND:VEVENT\r\n"))
        #expect(e.count == 1)
    }

    @Test func longPropertiesNothingReadsChangeNothingWhereverTheyStand() {
        let props = ["UID:a", "dtstart;TZID=Europe/Berlin:20261210T090000", "DTEND;TZID=Europe/Berlin:20261210T100000", "SUMMARY;LANGUAGE=en:Team: plan",
                     "RRULE:FREQ=DAILY;COUNT=4", "EXDATE;TZID=Europe/Berlin:20261211T090000", "STATUS:CONFIRMED"]
        let moved = ["UID:a", "RECURRENCE-ID;TZID=Europe/Berlin:20261212T090000", "DTSTART:20261212T150000Z", "DURATION:PT30M", "SUMMARY:Moved"]
        let unused = ["DESCRIPTION:DTSTART:20300101T000000Z " + String(repeating: "blah ", count: 60), "ATTENDEE;CN=\"SUMMARY:x\":mailto:a@b.c",
                      "SUMMARY-X:no", "RECURRENCE-IDS:20261210T090000Z", "BEGINNING:x", "UID", "é:x"]
        func event(_ p: [String], _ between: [String]) -> String {
            (["BEGIN:VEVENT"] + between + p.flatMap { [$0] + between } + ["END:VEVENT", ""]).joined(separator: "\r\n")
        }
        let plain = all(cal(event(props, []) + event(moved, [])))
        #expect(plain.map { $0.title } == ["Team: plan", "Moved", "Team: plan"])
        #expect(all(cal(event(props, unused) + event(moved, unused))) == plain)
    }

    @Test func aPropertyNothingReadsIsNotTakenApart() {
        // Looking for its colon through all its letters took seconds.
        let lines = ["BEGIN:VEVENT", "DTSTART:20261210T090000Z", "ATTENDEE;CN=" + String(repeating: "x", count: 10_000_000) + ":a", "END:VEVENT"]
        let began = Date()
        #expect(ICS.rawEvents(lines, nameless: "").count == 1)
        #expect(ICS.name(lines) == nil)
        #expect(Date().timeIntervalSince(began) < 1)
    }

    @Test func alarmsInsideAnEventDoNotChangeIt() {
        let e = all(cal("BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Dentist\r\nDTSTART:20261210T090000Z\r\nBEGIN:VALARM\r\nSUMMARY:Reminder\r\nTRIGGER:-PT15M\r\nEND:VALARM\r\nEND:VEVENT\r\n"))
        #expect(e.map { $0.title } == ["Dentist"])
    }
}

@Suite struct FeedsTests {
    @Test func onlyWebLinksAreTakenAndWebcalIsHttps() {
        #expect(Feeds.normalLink("  webcal://p01.calendar.example.com/a.ics ") == "https://p01.calendar.example.com/a.ics")
        #expect(Feeds.normalLink("https://calendar.google.com/calendar/ical/x/private-y/basic.ics") == "https://calendar.google.com/calendar/ical/x/private-y/basic.ics")
        #expect(Feeds.normalLink("HTTPS://Example.com/x") == "https://Example.com/x")
        for bad in ["", "http://example.com/a.ics", "file:///Users/x.ics", "https://", "https:///x", "call mum at 6", "https://a b.com", "javascript:alert(1)"] {
            #expect(Feeds.normalLink(bad) == nil, "\(bad)")
        }
        #expect(Feeds.normalLink("https://e.com/" + String(repeating: "a", count: 2048)) == nil)
    }

    @Test func aCalendarWithoutANameIsNamedAfterWhereItComesFrom() {
        #expect(Feeds.nameFromLink("https://calendar.google.com/calendar/ical/x/basic.ics") == "Google Calendar")
        #expect(Feeds.nameFromLink("https://outlook.live.com/owa/calendar/x/calendar.ics") == "Outlook")
        #expect(Feeds.nameFromLink("https://outlook.office365.com/owa/calendar/x/calendar.ics") == "Outlook")
        #expect(Feeds.nameFromLink("https://ext.todoist.com/export/ical/todoist?user_id=1") == "Todoist")
        #expect(Feeds.nameFromLink("https://example.org/cal.ics") == "Calendar")
    }

    private func ev(_ start: Int, allDay: Bool = false) -> CalEvent {
        CalEvent(title: "e\(start)", start: start, end: start + 30, allDay: allDay)
    }

    @Test func theNoteComesWithinTenMinutesOfTheStartAndOnlyOnce() {
        let events = [ev(1000), ev(1005), ev(1011), ev(990), ev(1003, allDay: true)]
        func due(_ now: Int, _ noted: Set<Feeds.Noted> = []) -> [Int] { Feeds.due(events, now: now, before: [10], noted: noted).map(\.start) }
        #expect(due(1000) == [1005], "not one already begun, too far off or all day")
        let noted: Set = [Feeds.Noted(start: 1005, title: "e1005", before: 10)]
        #expect(due(1000, noted).isEmpty, "noted once")
        #expect(due(1001, noted) == [1011], "now 10 minutes away")
    }

    @Test func eachNoteOfAnEventComesInItsTurnAndNeverTwoAtOnce() {
        let events = [ev(1000), ev(1000, allDay: true)]
        var noted = Set<Feeds.Noted>()
        func said(_ now: Int, _ before: [Int]) -> [Int] {
            let due = Feeds.due(events, now: now, before: before, noted: noted)
            noted.formUnion(due)
            return due.map(\.before)
        }
        #expect((988...1006).map { said($0, [10, 5, 0]) }.enumerated().filter { !$0.1.isEmpty }.map { [$0.0 + 988] + $0.1 }
                == [[990, 10], [995, 5], [1000, 0]])
        noted = []
        #expect(said(997, [10, 5, 0]) == [5] && said(997, [10, 5, 0]).isEmpty, "found late: only the nearest one")
        noted = []
        #expect(said(997, [0]).isEmpty && said(1004, [0]) == [0], "the Mac slept over the start")
        noted = []
        #expect(said(1005, [10, 5, 0]).isEmpty && said(1002, [10, 5]).isEmpty && said(995, []).isEmpty)
        #expect(Feeds.nextNote(events, now: 988, before: [10, 5, 0]) == 990 && Feeds.nextNote(events, now: 990, before: [10, 5, 0]) == 995)
        #expect(Feeds.nextNote(events, now: 990, before: [10, 0]) == 1000 && Feeds.nextNote(events, now: 1000, before: [10, 5, 0]) == nil)
    }

    @Test func theSettingsSayWhichNotesThereAre() {
        func notes(_ text: String) -> [Int] { Feeds.notes(Config.parse("[calendar]\n" + text).0.calendar) }
        #expect(notes("") == [10, 0] && notes("event_5_min = true") == [10, 5, 0])
        #expect(notes("event_reminders = false\nevent_start = false") == [])
    }

    @Test func anEventIsOnEveryDayItTouches() {
        let d = Day(year: 2026, month: 12, day: 10)
        let midnight = d.number * dayMin
        #expect(Feeds.touches(start: midnight + 600, end: midnight + 660, d))
        #expect(!Feeds.touches(start: midnight + dayMin, end: midnight + dayMin + 60, d), "the next day's")
        #expect(!Feeds.touches(start: midnight - dayMin, end: midnight, d), "yesterday's all-day event ends at midnight")
        #expect(Feeds.touches(start: midnight - 60, end: midnight + 60, d), "over midnight")
        #expect(Feeds.touches(start: midnight, end: midnight, d), "no length at all")
    }

    private func three() -> FeedState {
        var s = FeedState()
        s.feeds = (1...3).map { Feed(id: $0, name: "f\($0)", link: "https://a.com/\($0)", colourIndex: $0) }
        return s
    }

    private func ids(_ s: FeedState) -> [[Int]] { s.events.map { [$0.feed, $0.event.start] } }

    @Test func aCalendarRemovedWhileFetchingTakesNoOneElsesEvents() {
        var s = three()
        let fetched: [(feed: Int, events: [CalEvent]?)] = [(1, [ev(10)]), (2, [ev(20)]), (3, [ev(30)])]
        s.drop(at: 1)
        s.apply(fetched)
        #expect(ids(s) == [[1, 10], [3, 30]])
        #expect(s.feeds.map { $0.count } == [1, 1])
    }

    @Test func aCalendarThatCantBeReadKeepsItsLastEvents() {
        var s = three()
        s.apply([(1, [ev(10)]), (2, [ev(20), ev(21)])])
        s.apply([(1, nil), (2, [ev(22)])])
        #expect(ids(s) == [[1, 10], [2, 22]])
        #expect(s.feeds[0].count == 1, "still the last count")
    }

    @Test func removingACalendarLeavesTheOthersEvents() {
        var s = three()
        s.apply([(1, [ev(10)]), (2, [ev(20)]), (3, [ev(30)])])
        s.drop(at: 0)
        #expect(ids(s) == [[2, 20], [3, 30]])
        let gone = s.drop(at: 9)
        #expect(!gone)
        #expect(s.feeds.count == 2, "no such calendar: nothing happens")
    }

    @Test func theSameLinkTwiceOrOneTooManyIsRefused() {
        let s = three()
        #expect(s.noRoom(for: "https://a.com/2") == .already)
        #expect(s.noRoom(for: "https://a.com/4") == nil)
        var full = FeedState()
        full.feeds = (0..<Feeds.mostFeeds).map { Feed(id: $0, name: "", link: "https://b.com/\($0)", colourIndex: $0) }
        #expect(full.noRoom(for: "https://a.com/4") == .tooMany)
    }

    @Test func aCalendarsSecretLinkIsNeverPrinted() {
        let f = Feed(id: 1, name: "f1", link: "https://calendar.google.com/private-secret123/basic.ics", colourIndex: 1)
        var dumped = ""
        dump(f, to: &dumped)
        for shown in ["\(f)", String(describing: f), String(reflecting: f), dumped, "\([f])"] {
            #expect(!shown.contains("secret123"), "\(shown)")
            #expect(shown.contains("f1"), "\(shown)")
        }
    }

    @Test func eachCalendarGetsAColourOfItsOwn() {
        var s = FeedState()
        #expect(s.freeColour == 0)
        s.feeds = [Feed(id: 0, name: "", link: "", colourIndex: 0), Feed(id: 2, name: "", link: "", colourIndex: 2)]
        #expect(s.freeColour == 1)
        s.feeds = (0..<Feeds.colours.count).map { Feed(id: $0, name: "", link: "", colourIndex: $0) }
        #expect(s.freeColour == 0)
        #expect(Feed(id: 9, name: "", link: "", colourIndex: 7).colour == Feeds.colours[1], "a colour kept by an older version still shows")
    }

    @Test func aDayShowsItsEventsAllDayOnesFirstInTheirCalendarsColour() {
        let d = Day(year: 2026, month: 12, day: 10)
        let m = d.number * dayMin
        var s = three()
        s.apply([(1, [ev(m + 600), ev(m + 300)]), (3, [CalEvent(title: "Holiday", start: m, end: m + dayMin, allDay: true), ev(m + dayMin + 5)])])
        let on = s.on(d)
        #expect(on.map { $0.event.title } == ["Holiday", "e\(m + 300)", "e\(m + 600)"])
        #expect(on.map { $0.colour } == [Feeds.colours[3], Feeds.colours[1], Feeds.colours[1]])
        #expect(s.days(in: Month(of: d)) == [10: [Feeds.colours[1], Feeds.colours[3]], 11: [Feeds.colours[3]]])
        #expect(s.days(in: Month(year: 2026, month: 11)).isEmpty)
    }

    @Test func theMonthsMarksAreThoseAskingEveryDayGives() {
        var s = three()
        let first = day(2026, 11, 1)
        // Of every length from none to 40 days, at every hour, from before November to after February.
        s.apply((1...3).map { feed in
            (feed, (0..<25).map { i in
                let start = first - 45 * dayMin + (i * 7 + feed) * 1000, long = [0, 60, dayMin, 40 * dayMin][(i + feed) % 4]
                return CalEvent(title: "", start: start, end: start + long, allDay: long == dayMin)
            } + [CalEvent(title: "", start: day(2026, 11, 30) + 1380, end: day(2026, 12, 1), allDay: false)])
        })
        for m in 9...14 {
            let month = Month(year: 2026 + (m - 1) / 12, month: (m - 1) % 12 + 1)
            var asked: [Int: [RGBA]] = [:]
            for d in 1...month.days {
                let on = s.on(Day(year: month.year, month: month.month, day: d)).map { $0.colour }
                if !on.isEmpty { asked[d] = s.feeds.map { $0.colour }.filter(on.contains) }
            }
            #expect(s.days(in: month) == asked, "\(m)")
        }
    }

    @Test func aMonthOfAFullCalendarIsMarkedInOnePass() {
        var s = three()
        let first = day(2026, 12, 1)
        s.apply([(1, (0..<ICS.mostEvents).map { ev(first + ($0 * 7919) % (400 * dayMin)) })])
        let began = Date()
        // 100 draws: 14 seconds when every day went through all events.
        for _ in 0..<100 { #expect(s.days(in: Month(year: 2026, month: 12)).count == 31) }
        #expect(Date().timeIntervalSince(began) < 5)
    }

    @Test func theWindowKeptReachesTwoMonthsBackAndAYearOn() {
        let today = Day(year: 2026, month: 12, day: 10)
        let (from, to) = Feeds.window(today: today)
        #expect(from == (today.number - 62) * dayMin)
        #expect(to == (today.number + 400) * dayMin)
        let file = Data(cal("X-WR-CALNAME:Team\r\nBEGIN:VEVENT\r\nUID:a\r\nSUMMARY:old\r\nDTSTART:20250101T090000Z\r\nEND:VEVENT\r\n"
                + "BEGIN:VEVENT\r\nUID:b\r\nSUMMARY:soon\r\nDTSTART:20261212T090000Z\r\nEND:VEVENT\r\n").utf8)
        let got = try? Feeds.read(file, today: today, local: utcIsLocal).get()
        #expect(got?.name == "Team")
        #expect(got?.events.map { $0.title } == ["soon"])
        #expect(Feeds.read(Data("<html>Sign in</html>".utf8), today: today, local: utcIsLocal).failure == .notCalendar)
    }

    @Test func eachProviderOpensItsOwnSettingsOverHttps() {
        #expect(FeedProvider.all.map { $0.name } == ["Google", "Outlook", "Todoist"])
        for p in FeedProvider.all {
            #expect(p.page.hasPrefix("https://"), "\(p.name)")
            #expect(p.steps.count == 3)
            #expect(p.steps.allSatisfy { !$0.isEmpty })
        }
    }
}

private extension Result {
    var failure: Failure? {
        if case .failure(let e) = self { return e }
        return nil
    }
}
