// Reminders: said once when their time comes (or as soon as the app runs
// again after it, however late), and kept until a week after it so the
// calendar still shows them.
// Pure: the list only; the waiting is done by the Calendar tab.

import Foundation

public struct Reminder: Codable, Equatable {
    public var what: String
    /// Minutes of local time since 1970.
    public var at: Int
    /// For one given as a length of time ("in 30 minutes"): the moment itself, in seconds since 1970. On the
    /// night the clocks change, half an hour from now is not what the clock will show in 30 of its minutes.
    public var instant: Int?
    /// The island has said it.
    public var said: Bool
    /// The user has looked at the Calendar tab since.
    public var seen: Bool

    public init(what: String, at: Int, instant: Int? = nil, said: Bool = false, seen: Bool = false) {
        self.what = what
        self.at = at
        self.instant = instant
        self.said = said
        self.seen = seen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        what = try c.decode(String.self, forKey: .what)
        at = try c.decode(Int.self, forKey: .at)
        instant = try c.decodeIfPresent(Int.self, forKey: .instant)
        said = try c.decodeIfPresent(Bool.self, forKey: .said) ?? false
        seen = try c.decodeIfPresent(Bool.self, forKey: .seen) ?? false
    }

    public var day: Day { WallClock.day(of: at) }

    /// Whether its time has come: by the moment itself when it has one, else by the clock on the wall.
    func isDue(now: Int, real: Int?) -> Bool {
        if let instant = instant, let real = real { return instant <= real }
        return at <= now
    }

    /// The moment it is due.
    public func fires(zone: TimeZone = .current) -> Date {
        instant.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? WallClock.date(minutes: at, zone: zone)
    }
}

public struct ReminderList: Equatable {
    public static let most = 200
    /// Those that were said stay in the calendar this long after their time.
    static let keep = 7 * WallClock.dayMin

    /// By time, the first one first.
    public private(set) var list: [Reminder]

    public init(_ list: [Reminder] = [], now: Int) {
        self.list = ReminderList.withoutOld(list, now: now).sorted { $0.at < $1.at }
    }

    static func withoutOld(_ list: [Reminder], now: Int) -> [Reminder] {
        list.filter { !($0.said && $0.at <= now - keep) }
    }

    /// Those of a day, the first one first.
    public func on(_ d: Day) -> [Reminder] {
        list.filter { $0.day == d }
    }

    /// Days in `month` that have one.
    public func days(in month: Month) -> Set<Int> {
        Set(list.filter { Month(of: $0.day) == month }.map { $0.day.day })
    }

    /// The next one to come.
    public var next: Reminder? { coming.min { $0.fires() < $1.fires() } }

    /// The ones still to come, the first one first.
    public var coming: [Reminder] { list.filter { !$0.said } }

    /// Said, but the user may not have been there.
    public var unseen: Int { list.filter { $0.said && !$0.seen }.count }

    /// False when there are too many already.
    @discardableResult
    public mutating func add(_ what: String, at: Int, instant: Int? = nil) -> Bool {
        guard list.count < ReminderList.most else { return false }
        let place = list.firstIndex { $0.at > at } ?? list.count
        list.insert(Reminder(what: what, at: at, instant: instant), at: place)
        return true
    }

    @discardableResult
    public mutating func remove(at: Int, what: String) -> Bool {
        guard let i = list.firstIndex(where: { $0.at == at && $0.what == what }) else { return false }
        list.remove(at: i)
        return true
    }

    /// The user looked; true when that changed something.
    @discardableResult
    public mutating func see() -> Bool {
        guard unseen > 0 else { return false }
        for i in list.indices where list[i].said { list[i].seen = true }
        return true
    }

    /// Those whose time has come, each only once. `now` is the clock on the wall (minutes), `real` the moment
    /// (seconds since 1970) for those that have one.
    public mutating func takeDue(now: Int, real: Int? = nil) -> [Reminder] {
        let due = list.filter { !$0.said && $0.isDue(now: now, real: real) }
        list = ReminderList.withoutOld(list, now: now)
        for i in list.indices where list[i].isDue(now: now, real: real) { list[i].said = true }
        return due
    }
}
