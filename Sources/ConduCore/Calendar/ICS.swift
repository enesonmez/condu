// Reads a calendar file (iCalendar, RFC 5545) as served by Google Calendar,
// Outlook or Todoist: its events between two times, repeating ones laid out
// by `RepeatRule`. Times come out in local minutes since 1970, as reminders
// count them (see `WallClock`).

import Foundation

/// One event, or one time of a repeating one.
public struct CalEvent: Equatable {
    public var title: String
    /// Local minutes since 1970.
    public var start: Int
    public var end: Int
    /// All day long: `start` is the day's midnight.
    public var allDay: Bool

    public init(title: String, start: Int, end: Int, allDay: Bool) {
        self.title = title
        self.start = start
        self.end = end
        self.allDay = allDay
    }
}

public enum ICS {
    /// The most times one repeating event is laid out.
    static let mostTimes = 1000
    /// The most events read from one file, and kept from it.
    public static let mostEvents = 20_000
    /// The most days gone through in one file to count its repeating events from their first time to the window. Room for
    /// 800 daily ones since 2010 that still go on; without it 20,000 that never match took 40 seconds.
    static let mostWalk = 5_000_000
    /// Years outside these are taken for "never" or a mistake, and left out.
    static let years = 1900...2200
    static let dayMin = WallClock.dayMin
    /// The longest an event is taken to last (minutes): a year.
    static let longest = 366 * dayMin
    /// The longest a calendar's name is kept.
    static let nameMost = 40
    /// The title of an event that has none (a "busy" block), in English.
    public static let nameless = "Busy"

    /// Turns an instant (seconds since 1970, UTC) into the clock seconds of
    /// the zone the user is in.
    public typealias Local = (Int) -> Int

    public static func local(in zone: TimeZone = .current) -> Local {
        { Zones.clock(utc: $0, in: zone) }
    }

    /// The events of a file's `lines` (see `unfold`) that touch `from..<to` (local
    /// minutes), first ones first; nil when it is no calendar at all (a web page, say).
    static func read(_ lines: [String], from: Int, to: Int, local: Local, nameless: String = ICS.nameless, walk: Int = mostWalk) -> [CalEvent]? {
        guard lines.contains(where: { $0.drop(while: { $0 == "\u{feff}" }).uppercased() == "BEGIN:VCALENDAR" }) else { return nil }
        let raws = rawEvents(lines, nameless: nameless)
        // Times of repeating events moved elsewhere, by event.
        var moved = Set<Moved>()
        for r in raws where !r.uid.isEmpty {
            if let at = r.recurrenceID?.local(local) { moved.insert(Moved(uid: r.uid, at: at)) }
        }
        var out: [CalEvent] = []
        var walk = walk
        all: for r in raws where !r.cancelled {
            for e in r.times(from: from, to: to, walk: &walk, local) {
                if r.recurrenceID == nil, moved.contains(Moved(uid: r.uid, at: e.start)) { continue }
                guard e.start < to, max(e.end, e.start + 1) > from else { continue }
                out.append(e)
                if out.count >= mostEvents { break all }
            }
        }
        out.sort { ($0.start, $0.title) < ($1.start, $1.title) }
        return out
    }

    /// The calendar's own name, when it gives one.
    static func name(_ lines: [String]) -> String? {
        for line in lines {
            guard line.prefix(12).uppercased() == "X-WR-CALNAME", let p = Prop(line), p.name == "X-WR-CALNAME" else { continue }
            let n = String(unescape(p.value).trimmingCharacters(in: .whitespaces).prefix(nameMost))
            return n.isEmpty ? nil : n
        }
        return nil
    }

    private struct Moved: Hashable {
        var uid: String
        var at: Int
    }

    /// The lines, long ones joined again (a line going on starts with a space).
    static func unfold<Bytes: BidirectionalCollection>(_ text: Bytes) -> [String] where Bytes.Element == UInt8 {
        // By bytes, before they are read as text: to Swift "\r\n" is one
        // character, and a fold may come in the middle of a letter.
        var out: [String] = []
        var line: [UInt8]?
        for piece in text.split(separator: 0x0A, omittingEmptySubsequences: false) {
            let bytes = piece.last == 0x0D ? piece.dropLast() : piece
            if let first = bytes.first, first == 0x20 || first == 0x09, line != nil {
                line?.append(contentsOf: bytes.dropFirst())
            } else {
                if let done = line { out.append(String(decoding: done, as: UTF8.self)) }
                line = Array(bytes)
            }
        }
        if let done = line { out.append(String(decoding: done, as: UTF8.self)) }
        return out
    }

    /// One line: `NAME;PARAM=x:value`.
    struct Prop {
        var name: String
        var params: [(String, String)] = []
        var value: String

        init?(_ line: String) {
            // The value starts at the first colon outside quotes.
            var quoted = false
            var colon: String.Index?
            for i in line.indices {
                let c = line[i]
                if c == "\"" { quoted.toggle() }
                if c == ":", !quoted {
                    colon = i
                    break
                }
            }
            guard let at = colon else { return nil }
            let head = line[..<at].split(separator: ";", omittingEmptySubsequences: false)
            guard let first = head.first else { return nil }
            name = first.uppercased()
            for p in head.dropFirst() {
                guard let eq = p.firstIndex(of: "=") else { continue }
                params.append((p[..<eq].uppercased(), p[p.index(after: eq)...].trimmingCharacters(in: CharacterSet(charactersIn: "\""))))
            }
            value = String(line[line.index(after: at)...])
        }

        func param(_ key: String) -> String? {
            params.first { $0.0 == key }?.1
        }

        /// Its value as times (EXDATE may hold several).
        var times: [When] {
            value.split(separator: ",", omittingEmptySubsequences: false).compactMap { When($0, self) }
        }
    }

    /// Where a time is told: in UTC, in a named zone, or as written (local).
    enum Zone: Equatable {
        case utc
        case named(TimeZone)
        case local
    }

    /// A time as the file gives it.
    struct When {
        /// Clock seconds.
        var at: Int
        var zone: Zone
        /// A whole day rather than a time.
        var date: Bool

        init(at: Int, zone: Zone, date: Bool) {
            self.at = at
            self.zone = zone
            self.date = date
        }

        init?(_ value: Substring, _ p: Prop) {
            let v = Substring(value.trimmingCharacters(in: .whitespaces))
            let inYears: (Int) -> Bool = { years.contains(Day(number: WallClock.floorDiv($0, 86_400)).year) }
            if p.param("VALUE")?.uppercased() == "DATE" || v.utf8.count == 8 {
                guard let day = Stamp.day(v), inYears(day * 86_400) else { return nil }
                self.init(at: day * 86_400, zone: .local, date: true)
                return
            }
            let utc = v.hasSuffix("Z") || v.hasSuffix("z")
            guard let at = Stamp.time(utc ? v.dropLast() : v), inYears(at) else { return nil }
            let zone: Zone = utc ? .utc : (p.param("TZID").map { Zones.named($0).map(Zone.named) ?? .local } ?? .local)
            self.init(at: at, zone: zone, date: false)
        }

        /// Local minutes since 1970.
        func local(_ local: Local) -> Int? {
            let t: Int
            switch zone {
            case .local: t = at
            case .utc: t = local(at)
            case .named(let z):
                guard let u = Zones.utc(clock: at, in: z) else { return nil }
                t = local(u)
            }
            return WallClock.floorDiv(t, 60)
        }

        /// What the clocks of `other` show then. A time as written stays as
        /// it is, and one in UTC does for an event that is told as written.
        func onClocks(of other: Zone) -> Int? {
            let utc: Int
            switch zone {
            case .local: return at
            case let z where z == other: return at
            case .utc: utc = at
            case .named(let z):
                guard let u = Zones.utc(clock: at, in: z) else { return nil }
                utc = u
            }
            if case .named(let z) = other { return Zones.clock(utc: utc, in: z) }
            return utc
        }
    }

    /// An event as written in the file.
    struct Raw {
        var uid: String
        var title: String
        var start: When
        var end: When?
        /// Minutes, from DURATION.
        var duration: Int?
        var rule: String?
        var skipped: [When]
        /// Which planned time of a repeating event this one replaces.
        var recurrenceID: When?
        var cancelled: Bool

        /// The properties read below; the others aren't even taken apart.
        static let names: Set<Substring> = ["DTSTART", "DTEND", "DURATION", "SUMMARY", "UID", "RRULE", "EXDATE", "RECURRENCE-ID", "STATUS"]

        init?(_ props: [Prop], nameless: String) {
            func find(_ name: String) -> Prop? { props.first { $0.name == name } }
            func first(_ name: String) -> When? { find(name)?.times.first }
            guard let start = first("DTSTART") else { return nil }
            self.start = start
            uid = find("UID")?.value ?? ""
            let summary = find("SUMMARY").map { unescape($0.value) } ?? ""
            title = summary.trimmingCharacters(in: .whitespaces).isEmpty ? nameless : summary
            end = first("DTEND")
            duration = find("DURATION").flatMap { ICS.duration($0.value) }
            rule = find("RRULE")?.value
            skipped = props.filter { $0.name == "EXDATE" }.flatMap { $0.times }
            recurrenceID = first("RECURRENCE-ID")
            cancelled = find("STATUS")?.value.trimmingCharacters(in: .whitespaces).uppercased() == "CANCELLED"
        }

        /// How long each time lasts (minutes).
        func length(_ local: Local) -> Int {
            var measured: Int?
            if let e = end?.local(local), let s = start.local(local), e - s > 0 { measured = e - s }
            return min(measured ?? duration ?? (start.date ? dayMin : 0), longest)
        }

        /// Its times that may touch `from..<to`.
        func times(from: Int, to: Int, walk: inout Int, _ local: Local) -> [CalEvent] {
            let length = self.length(local)
            func event(_ w: When) -> CalEvent? {
                guard let start = w.local(local) else { return nil }
                return CalEvent(title: title, start: start, end: start + length, allDay: w.date)
            }
            if recurrenceID == nil, let rule = rule, let starts = repeats(rule, from: from - length, to: to, walk: &walk) {
                return starts.compactMap(event)
            }
            // Once (or a rule `RepeatRule` can't follow, or not without counting too long).
            return event(start).map { [$0] } ?? []
        }

        /// The times a repeating event starts between `from` and `to`.
        func repeats(_ rule: String, from: Int, to: Int, walk: inout Int) -> [When]? {
            guard let rule = RepeatRule(rule) else { return nil }
            let zone = start.zone
            let skipped = Set(self.skipped.filter { !$0.date }.compactMap { $0.onClocks(of: zone) })
            // One without a time takes out the whole day, also of an event that has one.
            let days = Set(self.skipped.filter { $0.date }.map { $0.at })
            let inUTC: (Int) -> Int? = { at in
                if case .named(let z) = zone { return Zones.utc(clock: at, in: z) }
                return at
            }
            // Wide of the window: local time is at most a day from UTC.
            let times = rule.times(first: start.at, from: (from - dayMin) * 60, to: (to + dayMin) * 60, most: mostTimes, walk: &walk, utc: inUTC)
            return times?.filter { !skipped.contains($0) && !days.contains(WallClock.floorDiv($0, 86_400) * 86_400) }
                .map { When(at: $0, zone: zone, date: start.date) }
        }
    }

    /// The events of the file, alarms and time zones left out.
    static func rawEvents(_ lines: [String], nameless: String) -> [Raw] {
        var out: [Raw] = []
        var props: [Prop]?
        var inner = 0
        for line in lines {
            // Enough to know the line by: the longest name read has 13 letters.
            let upper = line.prefix(14).uppercased()
            if upper == "BEGIN:VEVENT" {
                props = []
                inner = 0
            } else if props != nil {
                if upper == "END:VEVENT" {
                    if let raw = Raw(props ?? [], nameless: nameless) { out.append(raw) }
                    props = nil
                    if out.count >= mostEvents { break }
                } else if upper.hasPrefix("BEGIN:") {
                    inner += 1
                } else if upper.hasPrefix("END:") {
                    inner -= 1
                } else if inner == 0, Raw.names.contains(upper.prefix { $0 != ";" && $0 != ":" }), let p = Prop(line) {
                    props?.append(p)
                }
            }
        }
        return out
    }

    /// Minutes in a DURATION such as `PT1H30M` or `P1D`; nil for one that
    /// isn't, or is too long to count.
    static func duration(_ value: String) -> Int? {
        var v = Substring(value.trimmingCharacters(in: .whitespaces))
        if v.hasPrefix("+") { v = v.dropFirst() }
        guard v.hasPrefix("P") else { return nil }
        var total = 0, n = 0, time = false
        for c in v.dropFirst() {
            let unit: Int
            switch c {
            case "0"..."9":
                guard let d = c.wholeNumberValue, c.isASCII else { return nil }
                let (m, o1) = n.multipliedReportingOverflow(by: 10)
                let (s, o2) = m.addingReportingOverflow(d)
                if o1 || o2 { return nil }
                n = s
                continue
            case "T":
                time = true
                continue
            case "W": unit = 7 * dayMin
            case "D": unit = dayMin
            case "H": unit = 60
            case "M" where time: unit = 1
            case "S": unit = 0
            default: return nil
            }
            let (part, o1) = n.multipliedReportingOverflow(by: unit)
            let (sum, o2) = total.addingReportingOverflow(part)
            if o1 || o2 { return nil }
            total = sum
            n = 0
        }
        return total
    }

    /// Text with its `\,`, `\;`, `\\` and line breaks undone (on one line).
    static func unescape(_ v: String) -> String {
        var out = ""
        var it = v.makeIterator()
        while let c = it.next() {
            if c == "\\" {
                if let next = it.next() { out.append(next == "n" || next == "N" ? " " : next) }
            } else {
                out.append(c)
            }
        }
        return out
    }
}
