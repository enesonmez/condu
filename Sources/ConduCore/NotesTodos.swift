// The Notes tab's notes and the Todo tab's tasks (pure).

import Foundation

public struct Note: Codable, Equatable {
    /// Stays the same while the note lives; the text field is named after it.
    public var id: Int
    public var text: String
    /// When it was last written in (ms since 1970).
    public var atMs: Int

    public init(id: Int, text: String, atMs: Int) {
        self.id = id
        self.text = text
        self.atMs = atMs
    }

    public var isBlank: Bool { text.unicodeScalars.allSatisfy(CharacterSet.whitespacesAndNewlines.contains) }

    /// As much of it as the list can show: a long note isn't read through at every draw.
    private var start: Substring { text.drop { $0.isWhitespace }.prefix(1000) }

    /// Its first line with something in it.
    public var title: String {
        for line in start.split(whereSeparator: \.isNewline) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty { return t }
        }
        return tr("New note")
    }

    /// The line after the title, for the list.
    public var preview: String {
        var seenTitle = false
        for line in start.split(whereSeparator: \.isNewline) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.isEmpty { continue }
            if seenTitle { return t }
            seenTitle = true
        }
        return ""
    }
}

public enum Notes {
    /// The most notes there are.
    public static let most = 100

    /// Without the blank ones, the last written in first.
    public static func tidied(_ notes: [Note]) -> [Note] {
        notes.filter { !$0.isBlank }.sorted { $0.atMs > $1.atMs }
    }

    public static func nextID(_ notes: [Note]) -> Int {
        (notes.map(\.id).max() ?? 0) + 1
    }
}

public struct Todo: Codable, Equatable {
    public var id: Int
    public var text: String
    /// Minutes of local time since 1970, as in the calendar's reminders.
    public var due: Int?
    public var done: Bool
    public var addedMs: Int

    public init(id: Int, text: String, due: Int? = nil, done: Bool = false, addedMs: Int) {
        self.id = id
        self.text = text
        self.due = due
        self.done = done
        self.addedMs = addedMs
    }
}

public enum Todos {
    /// The most tasks there are; more are not taken.
    public static let most = 300

    /// What to do and when; nil when nothing is typed. A time that can't be
    /// read, or is over, leaves the words as they are, without a day.
    public static func parse(_ text: String, now: Int, real: Date = Now.date,
                             zone: TimeZone = .current) -> (what: String, due: Int?)? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        switch ReminderWords.read(text, picked: WallClock.day(of: now), now: now, real: real, zone: zone) {
        case .success(let r): return (r.what, r.at)
        case .failure: return (text, nil)
        }
    }

    /// Open tasks first: those with a day by their time, then the newest.
    /// Done ones after, the newest first.
    public static func ordered(_ list: [Todo]) -> [Todo] {
        list.sorted { a, b in
            if a.done != b.done { return !a.done }
            let au = a.done || a.due == nil, bu = b.done || b.due == nil
            if au != bu { return !au }
            let ad = a.done ? 0 : (a.due ?? 0), bd = b.done ? 0 : (b.due ?? 0)
            if ad != bd { return ad < bd }
            return a.addedMs > b.addedMs
        }
    }

    /// Still open, and its time is over.
    public static func overdue(_ t: Todo, now: Int) -> Bool {
        guard let due = t.due else { return false }
        return !t.done && due < now
    }

    /// How the tasks stand: how many are open, how many of them are still to be done today and how many are late, and
    /// how many were ticked today.
    public static func standing(_ list: [Todo], now: Int, zone: TimeZone = .current) -> (open: Int, today: Int, late: Int, doneToday: Int) {
        let day = WallClock.day(of: now), open = list.filter { !$0.done }, late = open.filter { overdue($0, now: now) }.count
        return (open.count, open.filter { t in t.due.map { $0 >= now && WallClock.day(of: $0) == day } ?? false }.count, late,
                list.filter { $0.done && WallClock.today(Date(timeIntervalSince1970: Double($0.addedMs) / 1000), zone: zone) == day }.count)
    }

    public static func nextID(_ list: [Todo]) -> Int {
        (list.map(\.id).max() ?? 0) + 1
    }
}
