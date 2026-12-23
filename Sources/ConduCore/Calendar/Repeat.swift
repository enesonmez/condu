// The days a repeating event falls on: the RRULE of RFC 5545, for events
// that repeat daily or less often. Times here are "clock seconds": seconds
// since 1970 as a clock on the wall counts them, with no zone (a day's
// number times 86 400, plus the time of day).

import Foundation

public struct RepeatRule {
    enum Every {
        case day, week, month, year
    }

    /// The last time it may be, told in UTC or as the event's own clock shows.
    public enum Until: Equatable {
        case utc(Int)
        case clock(Int)
    }

    var every: Every
    var interval = 1
    var count: Int?
    public private(set) var until: Until?
    /// 0 Monday … 6 Sunday, as `Day.weekday`.
    var weekStart = 0
    /// Weekdays; with a number, the first, second or last of them.
    var days: [(n: Int, weekday: Int)] = []
    var monthDays: [Int] = []
    var yearDays: [Int] = []
    var months: [Int] = []
    var places: [Int] = []

    static let daySeconds = 86_400
    /// A longer rule is taken for a mistake: one that names every day of the year has about 1,400 characters.
    static let longest = 2048

    private static func weekday(_ s: Substring) -> Int? {
        ["MO", "TU", "WE", "TH", "FR", "SA", "SU"].firstIndex(of: String(s))
    }

    /// Whole numbers from 1 (or -1) to `most`, by commas.
    private static func numbers(_ v: Substring, most: Int) -> [Int]? {
        var out: [Int] = []
        for part in v.split(separator: ",", omittingEmptySubsequences: false) {
            guard let n = Int(part.trimmingCharacters(in: .whitespaces)), n != 0, (-most...most).contains(n) else { return nil }
            out.append(n)
        }
        return out
    }

    private static func until(_ v: Substring) -> Until? {
        let utc = v.hasSuffix("Z")
        let body = utc ? v.dropLast() : v
        if let day = Stamp.day(body) { return .clock(day * daySeconds + 23 * 3600 + 59 * 60 + 59) }
        guard let at = Stamp.time(body) else { return nil }
        return utc ? .utc(at) : .clock(at)
    }

    /// Nil for a rule that is wrong, or that this can't follow: more often
    /// than daily, or by the week's number or the hour.
    public init?(_ text: String) {
        guard text.utf8.count <= RepeatRule.longest else { return nil }
        let upper = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        var parts: [(Substring, Substring)] = []
        for p in upper.split(separator: ";") {
            guard let eq = p.firstIndex(of: "=") else { return nil }
            parts.append((p[..<eq], p[p.index(after: eq)...]))
        }
        guard let freq = parts.first(where: { $0.0 == "FREQ" })?.1 else { return nil }
        switch freq {
        case "DAILY": every = .day
        case "WEEKLY": every = .week
        case "MONTHLY": every = .month
        case "YEARLY": every = .year
        default: return nil
        }
        for (k, v) in parts {
            switch k {
            case "FREQ": break
            case "INTERVAL":
                guard let n = Int(v), (1...65_535).contains(n) else { return nil }
                interval = n
            case "COUNT":
                guard let n = Int(v), (0...4_294_967_295).contains(n) else { return nil }
                count = n
            case "UNTIL":
                guard let u = RepeatRule.until(v) else { return nil }
                until = u
            case "WKST":
                guard let w = RepeatRule.weekday(v) else { return nil }
                weekStart = w
            case "BYDAY":
                for d in v.split(separator: ",", omittingEmptySubsequences: false) {
                    let d = Substring(d.trimmingCharacters(in: .whitespaces))
                    guard d.count >= 2, let w = RepeatRule.weekday(d.suffix(2)) else { return nil }
                    let lead = d.dropLast(2)
                    if lead.isEmpty { days.append((0, w)) } else {
                        guard let n = Int(lead), n != 0, (-53...53).contains(n) else { return nil }
                        days.append((n, w))
                    }
                }
            case "BYMONTHDAY":
                guard let n = RepeatRule.numbers(v, most: 31) else { return nil }
                monthDays = n
            case "BYYEARDAY":
                guard let n = RepeatRule.numbers(v, most: 366) else { return nil }
                yearDays = n
            case "BYMONTH":
                guard let n = RepeatRule.numbers(v, most: 12), n.allSatisfy({ $0 > 0 }) else { return nil }
                months = n
            case "BYSETPOS":
                guard let n = RepeatRule.numbers(v, most: 366) else { return nil }
                places = n
            default:
                if k.hasPrefix("BY") { return nil }
            }
        }
    }

    /// What isn't said goes by the first time.
    private func filled(_ first: Day) -> RepeatRule {
        var r = self
        guard days.isEmpty, monthDays.isEmpty, yearDays.isEmpty else { return r }
        switch every {
        case .year:
            if r.months.isEmpty { r.months = [first.month] }
            r.monthDays = [first.day]
        case .month: r.monthDays = [first.day]
        case .week: r.days = [(0, first.weekday)]
        case .day: break
        }
        return r
    }

    /// The `k`th day, week, month or year from the one `first` is in: its
    /// first day, and the day after it (both as day numbers).
    private func period(_ first: Int, _ k: Int) -> (start: Int, end: Int)? {
        guard abs(k) < 4_000_000 else { return nil }
        let k = k * interval
        let day = Day(number: first)
        func month(_ n: Int) -> Int {
            Day(year: WallClock.floorDiv(n, 12), month: ((n % 12) + 12) % 12 + 1, day: 1).number
        }
        switch every {
        case .day: return (first + k, first + k + 1)
        case .week:
            let start = first - ((day.weekday - weekStart + 7) % 7) + 7 * k
            return (start, start + 7)
        case .month:
            let n = day.year * 12 + day.month - 1 + k
            return (month(n), month(n + 1))
        case .year:
            let y = day.year + k
            return (Day(year: y, month: 1, day: 1).number, Day(year: y + 1, month: 1, day: 1).number)
        }
    }

    /// Whether the rule's `BY…` parts take the day with this number.
    private func takes(_ number: Int) -> Bool {
        let day = Day(number: number)
        let ofMonth = Month(of: day).days
        let newYear = Day(year: day.year, month: 1, day: 1).number
        let ofYear = Day(year: day.year + 1, month: 1, day: 1).number - newYear
        func isIn(_ list: [Int], _ n: Int, _ length: Int) -> Bool {
            list.isEmpty || list.contains(n) || list.contains(n - length - 1)
        }
        guard months.isEmpty || months.contains(day.month), isIn(monthDays, day.day, ofMonth),
              isIn(yearDays, number - newYear + 1, ofYear) else { return false }
        if days.isEmpty { return true }
        let weekday = day.weekday
        return days.contains { $0.weekday == weekday && isNth($0.n, dayOfMonth: day.day - 1, dayOfYear: number - newYear, ofMonth, ofYear) }
    }

    /// Whether a day is the `n`th of its weekday in the month, or in the year
    /// for a yearly rule that names no month. The days count from 0.
    private func isNth(_ n: Int, dayOfMonth: Int, dayOfYear: Int, _ ofMonth: Int, _ ofYear: Int) -> Bool {
        if n == 0 || every == .day || every == .week { return true }
        let (at, length) = every == .year && months.isEmpty ? (dayOfYear, ofYear) : (dayOfMonth, ofMonth)
        return n > 0 ? at / 7 + 1 == n : (length - 1 - at) / 7 + 1 == -n
    }

    /// The times from `from` to `to` the rule gives to an event first on
    /// `first`, at most `most` (all in clock seconds). `utc` tells one of
    /// them in UTC. Nil when counting a rule with a COUNT up to `from` takes
    /// more days than `walk` has left; the days it took are taken off it.
    public func times(first: Int, from: Int, to: Int, most: Int, walk: inout Int, utc: (Int) -> Int?) -> [Int]? {
        let secs = RepeatRule.daySeconds
        let firstDay = WallClock.floorDiv(first, secs)
        let firstTime = first - firstDay * secs
        let toDay = WallClock.floorDiv(to, secs)
        let r = filled(Day(number: firstDay))
        var left = r.count
        var out: [Int] = []
        // Counted ones must be counted from the first; others can start near.
        let length: Int
        switch r.every {
        case .day: length = 1
        case .week: length = 7
        case .month: length = 31
        case .year: length = 366
        }
        var k = left != nil ? 0 : max(0, (from - first) / secs / (length * r.interval) - 1)
        while let (begin, end) = r.period(firstDay, k) {
            if begin > toDay { break }
            if left != nil, end * secs <= from {
                walk -= end - begin
                if walk < 0 { return nil }
            }
            // The first week begins with the event: BYSETPOS counts from there.
            let start = r.every == .week ? max(begin, firstDay) : begin
            var days: [Int] = []
            var d = start
            while d < end {
                if r.takes(d) { days.append(d) }
                d += 1
            }
            let n = days.count
            for (i, day) in days.enumerated() where r.places.isEmpty || r.places.contains(i + 1) || r.places.contains(i - n) {
                let at = day * secs + firstTime
                if at < first { continue }
                var over = false
                switch r.until {
                case .clock(let last)?: over = at > last
                case .utc(let last)?: over = utc(at).map { $0 > last } ?? true
                case nil: break
                }
                if over || at > to || left == 0 || out.count >= most { return out }
                if let l = left { left = l - 1 }
                if at >= from { out.append(at) }
            }
            k += 1
        }
        return out
    }
}

/// Dates and times as calendar files write them: "20261210", "20261210T093000".
enum Stamp {
    private static func digits(_ s: Substring) -> Int? {
        guard !s.isEmpty, s.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else { return nil }
        return Int(s)
    }

    /// The number of the day "YYYYMMDD" names, when there is such a day.
    static func day(_ s: Substring) -> Int? {
        guard s.utf8.count == 8, let y = digits(s.prefix(4)), let m = digits(s.dropFirst(4).prefix(2)), let d = digits(s.suffix(2)),
              (1...12).contains(m), d >= 1 else { return nil }
        let day = Day(year: y, month: m, day: d)
        return day.exists ? day.number : nil
    }

    /// The clock seconds "YYYYMMDDTHHMMSS" names.
    static func time(_ s: Substring) -> Int? {
        guard s.utf8.count == 15, s.dropFirst(8).first == "T", let day = day(s.prefix(8)) else { return nil }
        let t = s.suffix(6)
        guard let h = digits(t.prefix(2)), let m = digits(t.dropFirst(2).prefix(2)), let sec = digits(t.suffix(2)), h < 24, m < 60,
              sec <= 60 else { return nil }
        return day * 86_400 + h * 3600 + m * 60 + min(sec, 59)
    }
}
