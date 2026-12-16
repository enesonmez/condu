// Date sums for the calendar (Gregorian, pure). Times in Condu's calendar
// are "minutes of local time since 1970, as the clock on the wall shows
// them": a reminder for 18:00 stays at 18:00 whatever the time zone does.

import Foundation

public struct Day: Hashable, Comparable, Codable, CustomStringConvertible {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Days since 1 January 1970. A date that doesn't exist (31 February)
    /// counts on into the next month.
    public var number: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    public init(number: Int) {
        let z = number + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        self.init(year: m <= 2 ? y + 1 : y, month: m, day: d)
    }

    /// 0 is Monday, 6 Sunday.
    public var weekday: Int { (((number + 3) % 7) + 7) % 7 }

    public func adding(_ days: Int) -> Day { Day(number: number + days) }

    /// Whether there is such a date.
    public var exists: Bool { Day(number: number) == self }

    public static func < (a: Day, b: Day) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
}

public struct Month: Hashable, Comparable, CustomStringConvertible {
    public var year: Int
    public var month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init(of day: Day) {
        self.init(year: day.year, month: day.month)
    }

    public var first: Day { Day(year: year, month: month, day: 1) }
    public var next: Month { month == 12 ? Month(year: year + 1, month: 1) : Month(year: year, month: month + 1) }
    public var previous: Month { month == 1 ? Month(year: year - 1, month: 12) : Month(year: year, month: month - 1) }
    public var days: Int { next.first.number - first.number }

    /// Six weeks of days that show this month whole: the days before its
    /// first and after its last are the neighbours'. `firstWeekday`: 0 Monday … 6 Sunday.
    public func grid(firstWeekday: Int) -> [Day] {
        let lead = ((first.weekday - firstWeekday) % 7 + 7) % 7
        let start = first.number - lead
        return (0..<42).map { Day(number: start + $0) }
    }

    public static func < (a: Month, b: Month) -> Bool {
        (a.year, a.month) < (b.year, b.month)
    }

    public var description: String { String(format: "%04d-%02d", year, month) }
}

/// The clock on the wall.
public enum WallClock {
    public static let dayMin = 24 * 60

    /// Minutes of local time since 1970 at `date`.
    public static func minutes(_ date: Date = Now.date, zone: TimeZone = .current) -> Int {
        Int(((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 60).rounded(.down))
    }

    public static func today(_ date: Date = Now.date, zone: TimeZone = .current) -> Day {
        day(of: minutes(date, zone: zone))
    }

    public static func day(of minutes: Int) -> Day {
        Day(number: floorDiv(minutes, dayMin))
    }

    /// 0 to 1439: the time of day.
    public static func minuteOfDay(_ minutes: Int) -> Int {
        ((minutes % dayMin) + dayMin) % dayMin
    }

    /// The moment the wall clock shows `minutes`.
    public static func date(minutes: Int, zone: TimeZone = .current) -> Date {
        let d = day(of: minutes)
        let m = minuteOfDay(minutes)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let parts = DateComponents(year: d.year, month: d.month, day: d.day, hour: m / 60, minute: m % 60)
        return cal.date(from: parts) ?? Date(timeIntervalSince1970: Double(minutes) * 60 - Double(zone.secondsFromGMT()))
    }

    public static func floorDiv(_ a: Int, _ b: Int) -> Int {
        let q = a / b
        return (a % b != 0 && (a < 0) != (b < 0)) ? q - 1 : q
    }

    /// "18:00", or "6:00 PM" where the clock has twelve hours.
    public static func text(minuteOfDay m: Int, twelveHour: Bool) -> String {
        let h = (m / 60) % 24, min = m % 60
        if !twelveHour { return String(format: "%d:%02d", h, min) }
        let h12 = h % 12 == 0 ? 12 : h % 12
        return String(format: "%d:%02d %@", h12, min, h < 12 ? "AM" : "PM")
    }
}
