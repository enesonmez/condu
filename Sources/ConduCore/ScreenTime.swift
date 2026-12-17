// Screen time: how long each app was in front, and how long it ran behind
// the others meanwhile, for the last days. Only counted while its tab is
// on, and only kept in screentime.json: names of apps and minutes, nothing
// of what was done in them.

import Foundation

/// An app in front.
public struct FrontApp: Equatable {
    public var name: String
    /// Where the app is, for its icon.
    public var path: String

    public init(name: String, path: String) {
        self.name = name
        self.path = path
    }
}

/// An app of some days: milliseconds in front, and behind others.
public struct AppUse: Equatable {
    public var name: String
    public var front: Int
    public var behind: Int

    public init(name: String, front: Int, behind: Int) {
        self.name = name
        self.front = front
        self.behind = behind
    }
}

public struct ScreenLog: Codable, Equatable {
    /// Per day (its number) and app: milliseconds in front.
    var days: [Int: [String: Int]] = [:]
    /// The same for running while something else was in front.
    var behind: [Int: [String: Int]] = [:]
    /// Where each app is, for its icon. Not what an app is known by.
    var paths: [String: String] = [:]

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent([Int: [String: Int]].self, forKey: .days) ?? [:]
        behind = try c.decodeIfPresent([Int: [String: Int]].self, forKey: .behind) ?? [:]
        paths = try c.decodeIfPresent([String: String].self, forKey: .paths) ?? [:]
    }

    public var isEmpty: Bool { days.isEmpty && behind.isEmpty }

    public mutating func add(day: Int, _ app: FrontApp, ms: Int) {
        days[day, default: [:]][app.name, default: 0] += ms
        if paths[app.name] != app.path { paths[app.name] = app.path }
        forget(today: day)
    }

    public mutating func addBehind(day: Int, _ name: String, ms: Int) {
        behind[day, default: [:]][name, default: 0] += ms
        forget(today: day)
    }

    /// Every app that was in front on a day still kept.
    public var known: Set<String> { Set(paths.keys) }

    public func path(of name: String) -> String? { paths[name] }

    /// Days furthest from today go first, once there are too many. Not
    /// simply the old ones: a Mac that starts with a wrong date would lose
    /// them all.
    public mutating func forget(today: Int) {
        guard max(days.count, behind.count) > ScreenTime.kept else { return }
        func trim(_ d: inout [Int: [String: Int]]) {
            while d.count > ScreenTime.kept, let far = d.keys.max(by: { (abs($0 - today), $0) < (abs($1 - today), $1) }) {
                d[far] = nil
            }
        }
        trim(&days)
        trim(&behind)
        paths = paths.filter { name, _ in days.values.contains { $0[name] != nil } }
    }

    public func total(_ range: ClosedRange<Int>) -> Int {
        days.filter { range.contains($0.key) }.values.reduce(0) { $0 + $1.values.reduce(0, +) }
    }

    /// The apps of some days, the most used first.
    public func apps(_ range: ClosedRange<Int>) -> [AppUse] {
        var sums: [String: (front: Int, behind: Int)] = [:]
        for (day, apps) in days where range.contains(day) {
            for (name, ms) in apps { sums[name, default: (0, 0)].front += ms }
        }
        for (day, apps) in behind where range.contains(day) {
            for (name, ms) in apps { sums[name, default: (0, 0)].behind += ms }
        }
        return sums.map { AppUse(name: $0.key, front: $0.value.front, behind: $0.value.behind) }
            .sorted { ($0.front, $0.behind, $1.name) > ($1.front, $1.behind, $0.name) }
    }

    /// How many of the days anything was counted on.
    public func usedDays(_ range: ClosedRange<Int>) -> Int {
        days.keys.filter { range.contains($0) }.count
    }
}

public enum ScreenTime {
    /// Days shown, with today; and kept.
    public static let days = 7
    static let kept = 14
    public static let minute = 60_000
    /// How often the clock is looked at while the screen is on (seconds).
    public static let every = 15.0
    /// A longer gap than this was sleep, not use (ms).
    static let mostMs = 40_000
    /// Nobody is there after this long without keys or mouse, unless something plays.
    static let awayMs = 2 * 60_000
    /// What runs behind the front is looked for at every so many looks.
    static let looks = 4
    /// Written to disk this often while something changed (ms).
    public static let saveMs = 60_000
    /// Apps listed at most; the rest are seconds.
    public static let most = 30
    /// The second click on the bin within this long forgets everything (ms).
    public static let clearConfirmMs = 3000

    /// Today and the days before it that are shown.
    public static func week(_ today: Int) -> ClosedRange<Int> {
        (today - days + 1)...today
    }

    /// "2 h 5 min", "12 min", "under 1 min", "0 min".
    public static func timeText(_ ms: Int) -> String {
        let m = ms / minute
        switch (m / 60, m % 60) {
        case (0, 0): return ms == 0 ? tr("0 min") : tr("under 1 min")
        case (0, let min): return trf("{} min", min)
        case (let h, 0): return trf("{} h", h)
        case (let h, let min): return trf("{} h {} min", h, min)
        }
    }

    /// Whether somebody is there: keys or mouse lately, or something plays
    /// (a video, a call) that keeps the screen on.
    public static func present(idleMs: Int, playing: Bool) -> Bool {
        idleMs < awayMs || playing
    }
}

/// Turns looks at the Mac ("this app is in front now") into the log. The
/// time since the last look goes to the app that was in front then.
public struct ScreenCounter: Equatable {
    public var log: ScreenLog
    /// Something was counted since the log was last written.
    public var dirty = false
    private var lastMs: Int?
    private var front: FrontApp?
    private var looked = 0
    private var running: Set<String> = []

    public init(_ log: ScreenLog = ScreenLog()) {
        self.log = log
    }

    /// Whether the apps running behind should be asked for at this look.
    public var wantsRunning: Bool { looked % ScreenTime.looks == 0 }

    /// A look at `nowMs` (a clock that only counts up): `front` is the app
    /// in front now, `running` the names of the apps that run (when asked
    /// for). The span since the last look is counted for the app that was
    /// in front, unless it was sleep or nobody was there.
    public mutating func look(nowMs: Int, today: Int, front now: FrontApp?, running names: [String]?, idleMs: Int, playing: Bool) {
        defer {
            lastMs = nowMs
            front = now
        }
        if let names = names { running = Set(names).intersection(log.known) }
        looked += 1
        guard let last = lastMs else { return }
        let ms = nowMs - last
        guard ms > 0, ms <= ScreenTime.mostMs, ScreenTime.present(idleMs: idleMs, playing: playing) else { return }
        for name in running where name != front?.name {
            log.addBehind(day: today, name, ms: ms)
            dirty = true
        }
        if let app = front {
            log.add(day: today, app, ms: ms)
            dirty = true
        }
    }

    /// The Mac slept or the screen went off: the time until the next look is nobody's.
    public mutating func pause() {
        lastMs = nil
        front = nil
    }

    public mutating func clear() {
        log = ScreenLog()
        running = []
        dirty = true
    }
}
