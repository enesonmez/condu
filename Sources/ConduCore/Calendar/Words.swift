// "call mum 6pm" into what and when (pure). Carried over from the source
// project's calendar/words.rs, rule for rule, so the same sentences mean the
// same; but "in 24 hours" is this time tomorrow here, not 9:00.
// Times are minutes of local time since 1970 (see `WallClock`).

import Foundation

public enum ReminderWords {
    /// Why there is no reminder in the words.
    public enum Why: Error, Equatable {
        case noTime
        case past
    }

    static let dayMin = WallClock.dayMin
    /// A day without a time means this one (9:00), "tonight" this one (20:00).
    static let morning = 9 * 60
    static let evening = 20 * 60
    /// From this hour on a bare "7" or "at 7" on another day is in the morning.
    static let dayStarts = 7
    /// The furthest "in 3 hours", "in 2 weeks" can be.
    static let mostIn = 100_000
    /// Words that belong to the time after them.
    static let links: Set<String> = ["at", "@", "on", "by", "next", "this", "around", "from"]
    static let leads = ["remind me to ", "remind me ", "reminder "]
    static let weekdays = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    static let months = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
                         "november", "december"]

    /// A time as it was written.
    struct Clock: Equatable {
        var minute: Int
        /// Could be in the morning or in the evening.
        var either: Bool
    }

    /// The words, and which of them are about the time.
    struct Words {
        var all: [Substring]
        var low: [String]
        var used: [Bool]

        init(_ text: String) {
            all = text.split(whereSeparator: { $0.isWhitespace })
            low = all.map { word in
                var w = Substring(word)
                while let last = w.last, ",;!?.".contains(last) { w = w.dropLast() }
                return w.lowercased()
            }
            used = Array(repeating: false, count: all.count)
        }

        func at(_ i: Int) -> String { i >= 0 && i < low.count ? low[i] : "" }
        func before(_ i: Int) -> String { at(i - 1) }
        func isUsed(_ i: Int) -> Bool? { i >= 0 && i < used.count ? used[i] : nil }

        /// Takes `n` words from `i` on, and what leads up to them.
        mutating func take(_ i: Int, _ n: Int) {
            for k in i..<min(i + n, used.count) { used[k] = true }
            var b = i
            while b > 0, !used[b - 1], ReminderWords.links.contains(before(b)) {
                b -= 1
                used[b] = true
            }
        }

        func rest() -> String {
            zip(all, used).filter { !$0.1 }.map { String($0.0) }.joined(separator: " ")
        }
    }

    static func digits(_ s: Substring, most: Int) -> Int? {
        guard !s.isEmpty, s.count <= most, s.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(s)
    }

    /// "6", "6:30", "6.30" as hour and minute.
    static func hourMinute(_ s: String) -> (Int, Int)? {
        if let cut = s.firstIndex(where: { $0 == ":" || $0 == "." }) {
            let h = s[s.startIndex..<cut], m = s[s.index(after: cut)...]
            guard m.count == 2, let hh = digits(h, most: 2), let mm = digits(m, most: 2), mm < 60 else { return nil }
            return (hh, mm)
        }
        return digits(Substring(s), most: 2).map { ($0, 0) }
    }

    /// With "am" or "pm" after it.
    static func withHalf(_ s: String, _ half: String) -> Clock? {
        let late: Int
        switch half {
        case "am", "a.m": late = 0
        case "pm", "p.m": late = 12
        default: return nil
        }
        guard let (h, m) = hourMinute(s), (1...12).contains(h) else { return nil }
        return Clock(minute: (h % 12 + late) * 60 + m, either: false)
    }

    /// `s` is a time by itself; `led`: after "at", where less will do.
    static func clock(_ s: String, led: Bool) -> Clock? {
        if s == "noon" { return Clock(minute: 12 * 60, either: false) }
        if s == "midnight" { return Clock(minute: dayMin, either: false) }
        for half in ["am", "pm", "a.m", "p.m"] where s.hasSuffix(half) {
            if let c = withHalf(String(s.dropLast(half.count)), half) { return c }
        }
        if !led, !s.contains(":") { return nil }
        guard let (h, m) = hourMinute(s), h < 24 else { return nil }
        return Clock(minute: h * 60 + m, either: (1..<12).contains(h) && !s.hasPrefix("0"))
    }

    static func withoutAt(_ s: String) -> String {
        String(s.drop(while: { $0 == "@" }))
    }

    /// The time in the words; the last one counts.
    static func findClock(_ w: inout Words) -> (Int, Clock)? {
        for i in w.low.indices.reversed() where !w.used[i] {
            if let c = withHalf(withoutAt(w.at(i)), w.at(i + 1)) {
                w.take(i, 2)
                return (i, c)
            }
            if let c = clock(withoutAt(w.at(i)), led: w.at(i).hasPrefix("@")) {
                w.take(i, 1)
                return (i, c)
            }
        }
        // "at 6", unless more follows it ("at 5 Park Street").
        if w.low.count > 1 {
            for i in (1..<w.low.count).reversed() {
                let ends = i + 1 == w.low.count || w.used[i + 1]
                if ends, !w.used[i], ["at", "@"].contains(w.before(i)), let c = clock(w.at(i), led: true) {
                    w.take(i, 1)
                    return (i, c)
                }
            }
        }
        return nil
    }

    /// "in 10 minutes", "in 2h", "in half an hour", "in 3 days": minutes from now, and whether it was told in days.
    static func findIn(_ w: inout Words) -> (minutes: Int, inDays: Bool)? {
        guard w.low.count > 1 else { return nil }
        for i in 0..<(w.low.count - 1) where w.at(i) == "in" {
            if w.at(i + 1) == "half", w.at(i + 2) == "an", w.at(i + 3) == "hour" {
                w.take(i, 4)
                return (30, false)
            }
            let word = w.at(i + 1)
            let number = String(word.prefix(while: { $0.isASCII && $0.isNumber }))
            let tail = String(word.dropFirst(number.count))
            let n: Int, unit: String, words: Int
            if number.isEmpty {
                guard ["a", "an", "one"].contains(tail) else { continue }
                (n, unit, words) = (1, w.at(i + 2), 3)
            } else if tail.isEmpty {
                (n, unit, words) = (Int(number) ?? 0, w.at(i + 2), 3)
            } else {
                (n, unit, words) = (Int(number) ?? 0, tail, 2)
            }
            let each: Int
            switch unit {
            case "m", "min", "mins", "minute", "minutes": each = 1
            case "h", "hr", "hrs", "hour", "hours": each = 60
            case "d", "day", "days": each = dayMin
            case "week", "weeks": each = 7 * dayMin
            default: continue
            }
            if (1...mostIn).contains(n) {
                w.take(i, words)
                return (n * each, each >= dayMin)
            }
        }
        return nil
    }

    /// The place in `names` of `s`, written out or as its first letters.
    static func named(_ names: [String], _ s: String) -> Int? {
        names.firstIndex { $0 == s || ((3...4).contains(s.count) && $0.hasPrefix(s)) }
    }

    /// 1...31 out of "12", "12th", "3rd".
    static func dayNumber(_ s: String) -> Int? {
        var d = s
        for e in ["st", "nd", "rd", "th"] where s.hasSuffix(e) {
            d = String(s.dropLast(e.count))
            break
        }
        guard d.count <= 2, !d.isEmpty, d.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(d), (1...31).contains(n) else { return nil }
        return n
    }

    /// The next `day`.`month` that isn't over.
    static func nextDate(month: Int, day: Int, today: Day) -> Day? {
        for y in 0...8 {
            let d = Day(year: today.year + y, month: month, day: day)
            if d.exists, d >= today { return d }
        }
        return nil
    }

    /// A day in the words. `time`: where the time was found; short names of
    /// weekdays count only next to it ("fri 3pm", not "sun cream").
    static func findDay(_ w: inout Words, time: Int?, today: Day) -> (Day, Bool)? {
        for i in w.low.indices where !w.used[i] {
            let ahead: (Int, Bool)?
            switch w.at(i) {
            case "today": ahead = (0, false)
            case "tonight": ahead = (0, true)
            case "tomorrow", "tmrw", "tmr": ahead = (1, false)
            default: ahead = nil
            }
            if let (n, tonight) = ahead {
                w.take(i, 1)
                return (today.adding(n), tonight)
            }
            let byTime = time != nil && ((i > 0 && w.used[i - 1]) || w.isUsed(i + 1) == true)
            let led = ["on", "next", "this", "by"].contains(w.before(i))
            if let n = named(weekdays, w.at(i)), weekdays[n] == w.at(i) || byTime || led {
                let on = ((n - today.weekday) % 7 + 7) % 7
                w.take(i, 1)
                // "Next" and a day is never today.
                return (today.adding(on == 0 ? 7 : on), false)
            }
            for (m, d) in [(i, i + 1), (i + 1, i)] {
                guard w.isUsed(m) == false, w.isUsed(d) == false, let month = named(months, w.at(m)), let day = dayNumber(w.at(d)) else {
                    continue
                }
                guard let date = nextDate(month: month + 1, day: day, today: today) else { return nil }
                w.take(i, 2)
                return (date, false)
            }
        }
        return nil
    }

    static func capital(_ s: String) -> String {
        guard let first = s.first else { return "" }
        return first.uppercased() + s.dropFirst()
    }

    /// What to say, and when. `picked` is the day on show, for text that names none. `ahead` is the length of
    /// time for one given as "in 30 minutes": that many real minutes, whatever the clocks do meanwhile, and `at` is
    /// what they will show then. `real` is the moment they show `now` in `zone`.
    public static func read(_ text: String, picked: Day, now: Int, real: Date = Now.date,
                            zone: TimeZone = .current) -> Result<(what: String, at: Int, ahead: Int?), Why> {
        var body = Substring(text.drop(while: { $0.isWhitespace }))
        let low = body.lowercased()
        if let lead = leads.first(where: { low.hasPrefix($0) }) { body = body.dropFirst(lead.count) } else { body = Substring(text) }
        var w = Words(String(body))
        let today = WallClock.day(of: now)
        let ahead = findIn(&w)
        let at: Int
        var length: Int?
        if let a = ahead, !a.inDays {
            at = now + WallClock.minutes(real.addingTimeInterval(Double(a.minutes) * 60), zone: zone) - WallClock.minutes(real, zone: zone)
            length = a.minutes
        } else {
            let time = findClock(&w)
            let named: (Day, Bool)?
            if let a = ahead { named = (today.adding(a.minutes / dayMin), false) } else {
                named = findDay(&w, time: time?.0, today: today)
            }
            switch when(time?.1, named, picked: max(picked, today), today: today, now: now) {
            case .success(let t): at = t
            case .failure(let why): return .failure(why)
            }
        }
        var what = w.rest()
        while let last = what.last, ",;- ".contains(last) { what.removeLast() }
        what = capital(what)
        return .success((what.isEmpty ? tr("Reminder") : what, at, length))
    }

    static func when(_ time: Clock?, _ named: (Day, Bool)?, picked: Day, today: Day, now: Int) -> Result<Int, Why> {
        let (day, tonight) = named ?? (picked, false)
        let start = day.number * dayMin
        guard let t = time else {
            let at = start + (tonight ? evening : morning)
            return (named != nil || day > today) && at > now ? .success(at) : .failure(.noTime)
        }
        let half = dayMin / 2
        func later(_ d: Int) -> Int { d + (t.either && t.minute < dayStarts * 60 ? t.minute + half : t.minute) }
        if t.either, tonight || day == today {
            let both = [start + t.minute, start + t.minute + half]
            if let at = both.dropFirst(tonight ? 1 : 0).first(where: { $0 > now }) { return .success(at) }
        } else if later(start) > now {
            return .success(later(start))
        }
        // Over for today, and nobody said today: tomorrow.
        return named == nil ? .success(later(start + dayMin)) : .failure(.past)
    }
}
