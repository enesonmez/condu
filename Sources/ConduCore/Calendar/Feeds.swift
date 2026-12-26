// Calendars followed by their secret link (Google Calendar, Outlook,
// Todoist): read only, never written to. This is the pure part: which links
// are taken, what is kept of a calendar, which events are on a day and
// which are about to begin. Fetching and keeping are in `CalendarFeeds`.

import Foundation

/// One calendar as kept on disk.
public struct KeptFeed: Codable, Equatable {
    public var name: String
    /// The link, sealed.
    public var link: String
    public var colour: Int

    public init(name: String, link: String, colour: Int) {
        self.name = name
        self.link = link
        self.colour = colour
    }
}

/// One calendar followed.
public struct Feed: Equatable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Its events are known by it, while the app runs.
    public let id: Int
    public var name: String
    /// Secret: whoever has it reads the calendar.
    public var link: String
    public var colourIndex: Int
    /// Events found the last time it was read; nil before.
    public var count: Int?

    public init(id: Int, name: String, link: String, colourIndex: Int, count: Int? = nil) {
        self.id = id
        self.name = name
        self.link = link
        self.colourIndex = colourIndex
        self.count = count
    }

    public var colour: RGBA { Feeds.colours[((colourIndex % Feeds.colours.count) + Feeds.colours.count) % Feeds.colours.count] }

    /// Without the link: it is secret.
    public var description: String { "Feed(id: \(id), name: \(name), colour: \(colourIndex), count: \(count.map(String.init) ?? "-"))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["id": id, "name": name, "colour": colourIndex]) }
}

/// Where adding a link stands.
public enum FeedCheck: Equatable {
    case idle
    case checking
    case found(name: String, events: Int)
    /// Not a web link that starts with https:// or webcal://.
    case notALink
    /// The page answered, but with something else (often a sign-in page:
    /// the link is the calendar's public one, not its secret one).
    case notCalendar
    case noAnswer
    case already
    case tooMany
    /// It could be read, but not kept: the key that seals its link may not be used.
    case noKey
}

/// The calendars followed and what was last read from them.
public struct FeedState {
    public var feeds: [Feed] = []
    /// Each with the id of the feed it came from.
    public var events: [(feed: Int, event: CalEvent)] = []
    public var check = FeedCheck.idle

    public init() {}

    /// Takes in what was fetched: for calendars still followed only (one may
    /// have been removed meanwhile), and one that couldn't be read (nil)
    /// keeps the events it had.
    public mutating func apply(_ fetched: [(feed: Int, events: [CalEvent]?)]) {
        for (id, found) in fetched {
            guard let list = found, let i = feeds.firstIndex(where: { $0.id == id }) else { continue }
            feeds[i].count = list.count
            events.removeAll { $0.feed == id }
            events.append(contentsOf: list.map { (id, $0) })
        }
    }

    /// Stops following calendar `i` and forgets its events, not the others'.
    @discardableResult
    public mutating func drop(at i: Int) -> Bool {
        guard feeds.indices.contains(i) else { return false }
        let id = feeds.remove(at: i).id
        events.removeAll { $0.feed == id }
        return true
    }

    /// Why one more calendar, behind `link`, can't be followed; nil when it can.
    public func noRoom(for link: String) -> FeedCheck? {
        if feeds.contains(where: { $0.link == link }) { return .already }
        if feeds.count >= Feeds.mostFeeds { return .tooMany }
        return nil
    }

    /// The first colour not taken yet (or the next in turn).
    public var freeColour: Int {
        (0..<Feeds.colours.count).first { c in !feeds.contains { $0.colourIndex == c } } ?? feeds.count % Feeds.colours.count
    }

    /// The events on a day, in their calendar's colour: all-day ones first.
    public func on(_ day: Day) -> [(colour: RGBA, event: CalEvent)] {
        let found = events.filter { Feeds.touches(start: $0.event.start, end: $0.event.end, day) }
        let sorted = found.enumerated().sorted { a, b in
            let ka = (a.element.event.allDay ? 0 : 1, a.element.event.start, a.offset)
            let kb = (b.element.event.allDay ? 0 : 1, b.element.event.start, b.offset)
            return ka < kb
        }
        return sorted.map { item in
            (feeds.first { $0.id == item.element.feed }?.colour ?? Feeds.colours[0], item.element.event)
        }
    }

    /// The days of a month that have an event, each with its calendars'
    /// colours, once each. Asked at every draw, so the events are gone
    /// through once, not once for each day.
    public func days(in month: Month) -> [Int: [RGBA]] {
        let first = month.first.number, last = first + month.days - 1
        var seen: [Int: Set<Int>] = [:]
        for (feed, e) in events {
            let from = max(first, WallClock.floorDiv(e.start, WallClock.dayMin))
            let to = min(last, WallClock.floorDiv(max(e.end - 1, e.start), WallClock.dayMin))
            if from > to { continue }
            for d in from...to { seen[d - first + 1, default: []].insert(feed) }
        }
        return seen.mapValues { ids in feeds.filter { ids.contains($0.id) }.map { $0.colour } }
    }
}

public enum Feeds {
    /// How often the events are fetched again (seconds).
    public static let every = 30.0 * 60
    /// One that was never read yet shows nothing at all (at the start the network may not be there): it is asked again
    /// after this long, this many times.
    public static let unreadEvery = 60.0, unreadTries = 5
    /// Or sooner, when the tab is opened and the last read is older than this (seconds).
    public static let stale = 5.0 * 60
    /// An event that started less than this many minutes ago is still said to have started (the Mac slept).
    static let late = 5
    /// The days kept, around today.
    static let daysBack = 62
    static let daysOn = 400
    public static let mostFeeds = 8
    static let longestLink = 2048
    /// A larger calendar file is refused.
    public static let mostBytes = 10 * 1024 * 1024
    /// One colour per calendar, in turn.
    public static let colours: [RGBA] = [
        RGBA(0x4C, 0x9A, 0xFF), RGBA(0x34, 0xC7, 0x59), RGBA(0xFF, 0x9F, 0x0A), RGBA(0xFF, 0x5E, 0x8A), RGBA(0xB4, 0x7C, 0xFF),
        RGBA(0x30, 0xC8, 0xC8),
    ]

    /// A note about an event.
    public struct Noted: Hashable {
        public var start: Int
        public var title: String
        /// How many minutes before its start the note is for; 0 when it starts.
        public var before: Int
    }

    /// How many minutes before an event the settings want a note.
    public static func notes(_ c: CalendarConfig) -> [Int] {
        (c.eventReminders ? [10] : []) + (c.eventFive ? [5] : []) + (c.eventStart ? [0] : [])
    }

    /// The notes to give now, of those not given yet: one for an event at most, the one nearest to its start whose time has
    /// come. All-day events have none.
    public static func due(_ events: [CalEvent], now: Int, before: [Int], noted: Set<Noted>) -> [Noted] {
        events.filter { !$0.allDay }.compactMap { e in
            let left = e.start - now
            guard let b = before.filter({ $0 == 0 ? (1 - late...0).contains(left) : left > 0 && left <= $0 }).min() else { return nil }
            let note = Noted(start: e.start, title: e.title, before: b)
            return noted.contains(note) ? nil : note
        }
    }

    /// When the next note is due.
    public static func nextNote(_ events: [CalEvent], now: Int, before: [Int]) -> Int? {
        events.filter { !$0.allDay }.flatMap { e in before.map { e.start - $0 } }.filter { $0 > now }.min()
    }

    /// The window of events kept: local minutes around today.
    public static func window(today: Day) -> (from: Int, to: Int) {
        ((today.number - daysBack) * WallClock.dayMin, (today.number + daysOn) * WallClock.dayMin)
    }

    /// Whether an event lasting from `start` to `end` is on day `d`.
    public static func touches(start: Int, end: Int, _ d: Day) -> Bool {
        let day = d.number * WallClock.dayMin
        return start < day + WallClock.dayMin && max(end, start + 1) > day
    }

    /// The link as fetched: webcal:// is https://, and nothing else is taken.
    public static func normalLink(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t.utf8.count <= longestLink, !t.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) })
        else { return nil }
        let lower = t.lowercased()
        for prefix in ["https://", "webcal://", "webcals://"] where lower.hasPrefix(prefix) {
            let rest = t.dropFirst(prefix.count)
            return rest.contains(".") && !rest.hasPrefix("/") ? "https://" + rest : nil
        }
        return nil
    }

    /// A name for a calendar without one of its own, from where it comes.
    public static func nameFromLink(_ link: String) -> String {
        let rest = link.hasPrefix("https://") ? link.dropFirst(8) : Substring(link)
        let host = rest.split(omittingEmptySubsequences: false) { $0 == "/" || $0 == "?" }.first.map { $0.lowercased() } ?? ""
        if host.hasSuffix("google.com") { return "Google Calendar" }
        if host.contains("outlook") || host.hasSuffix("office365.com") || host.hasSuffix("live.com") { return "Outlook" }
        if host.hasSuffix("todoist.com") { return "Todoist" }
        return "Calendar"
    }

    /// The calendar in `data`: its own name, if it gives one, and its events
    /// around `today`. Fails with `.notCalendar` for anything else.
    public static func read(_ data: Data, today: Day, local: ICS.Local, nameless: String = ICS.nameless) -> Result<(name: String?, events: [CalEvent]), FeedProblem> {
        let lines = ICS.unfold(data)
        let (from, to) = window(today: today)
        guard let events = ICS.read(lines, from: from, to: to, local: local, nameless: nameless) else { return .failure(.notCalendar) }
        return .success((ICS.name(lines), events))
    }
}

/// Why a calendar couldn't be read.
public enum FeedProblem: Error, Equatable {
    case notCalendar
    case noAnswer

    public var check: FeedCheck { self == .notCalendar ? .notCalendar : .noAnswer }
}

/// Where the secret link of a calendar is found: the service's name, its
/// settings page, and the steps (in English: `tr` where shown).
public struct FeedProvider {
    public var name: String
    public var page: String
    public var steps: [String]

    public static let all: [FeedProvider] = [
        FeedProvider(name: "Google", page: "https://calendar.google.com/calendar/r/settings", steps: [
            "Open Google Calendar's settings with the button below.",
            "On the left, under “Settings for my calendars”, pick a calendar.",
            "Copy “Secret address in iCal format”, then press Paste link.",
        ]),
        FeedProvider(name: "Outlook", page: "https://outlook.live.com/calendar/0/options/calendar/SharedCalendars", steps: [
            "Open Outlook's shared calendar settings with the button below.",
            "Under “Publish a calendar”, pick a calendar and “Can view all details”, then Publish.",
            "Copy the ICS link, then press Paste link.",
        ]),
        FeedProvider(name: "Todoist", page: "https://app.todoist.com/app/settings/integrations", steps: [
            "Open Todoist's integration settings with the button below.",
            "Find “Calendar Subscription URL” (or a project's “Project calendar feed”).",
            "Copy the link, then press Paste link.",
        ]),
    ]
}
