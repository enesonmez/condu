// Pure calculations for the Task Manager: which processes are one app, how
// much of the Mac an app uses, the order of the list, finding by name, and
// the steps of ending an app (asked politely first, forced only after the
// user says so again).

import Foundation

/// One running process, as sampled.
public struct ProcSample: Equatable {
    public var pid: Int
    /// When it started (seconds since 1970): a pid given to another process later is not the same one.
    public var started: Int
    /// Where its program is.
    public var path: String
    /// Processor time used so far, in nanoseconds.
    public var cpuNs: UInt64
    /// Memory that is its own, in bytes.
    public var memory: UInt64

    public init(pid: Int, started: Int, path: String, cpuNs: UInt64, memory: UInt64) {
        self.pid = pid
        self.started = started
        self.path = path
        self.cpuNs = cpuNs
        self.memory = memory
    }

    public var id: ProcID { ProcID(pid: pid, started: started) }
}

public struct ProcID: Hashable {
    public var pid: Int
    public var started: Int

    public init(pid: Int, started: Int) {
        self.pid = pid
        self.started = started
    }
}

/// One row of the list: an app with all its processes, or a program without an app.
public struct TaskRow: Equatable {
    /// What it is grouped by: the app's folder ("/Applications/Notes.app"), or the program's path.
    public var key: String
    public var name: String
    public var pids: [Int]
    /// 0 to 100, share of the whole Mac.
    public var cpu: Double
    public var memory: UInt64
    /// An app (it has a folder ending in .app) rather than a bare program.
    public var isApp: Bool

    public init(key: String, name: String, pids: [Int], cpu: Double, memory: UInt64, isApp: Bool) {
        self.key = key
        self.name = name
        self.pids = pids
        self.cpu = cpu
        self.memory = memory
        self.isApp = isApp
    }
}

public enum TaskLogic {
    /// Readings kept for a sparkline.
    public static let history = 60
    /// How often the Mac is measured while the tab is open (seconds), and the first time sooner.
    public static let sampleEvery = 1.0
    public static let firstSample = 0.3
    /// How often the tab looks whether the island has reached its size, before its first look at the Mac (seconds).
    public static let islandWait = 0.1
    /// How long what macOS said about the apps is used while the same apps run (ns): an app can come to the Dock a moment after it starts.
    public static let namesEveryNs: UInt64 = 5_000_000_000
    /// How long a polite close may take before "Force end" is offered (ms).
    public static let forceAfterMs = 3000
    /// Rows listed at most.
    public static let most = 60
    static let mib: UInt64 = 1024 * 1024

    /// Share of the whole Mac (0 to 100) a process used between two samples.
    public static func cpuPercent(before: UInt64, now: UInt64, elapsedNs: UInt64, cpus: Int) -> Double {
        guard now >= before, elapsedNs > 0, cpus > 0 else { return 0 }
        return min(100, Double(now - before) * 100 / (Double(elapsedNs) * Double(cpus)))
    }

    /// Whether macOS must be asked about the apps again: other apps run than when it was asked, or that was a while ago.
    public static func asksNames(apps: Set<String>, asked: Set<String>, sinceNs: UInt64) -> Bool {
        apps != asked || sinceNs >= namesEveryNs
    }

    /// The app a program belongs to: the outermost folder ending in ".app"
    /// on its path (a browser's helpers live inside the browser's own).
    /// Nil for a bare program.
    public static func appFolder(_ path: String) -> String? {
        // Asked of every process at every look, twice: gone through as bytes, a tenth of the time that taking it apart took.
        let bytes = path.utf8
        var rest = bytes[...]
        while let dot = rest.firstIndex(of: UInt8(ascii: ".")) {
            rest = bytes[bytes.index(after: dot)...]
            let next = rest.prefix(4), letters = next.prefix(3).map { $0 | 0x20 }
            if letters == Array("app".utf8), next.count == 3 || next.last == UInt8(ascii: "/") {
                return String(path[..<bytes.index(dot, offsetBy: 4)])
            }
        }
        return nil
    }

    /// A name to show until macOS gives a better one: the app's folder
    /// without ".app", or the program's file name.
    public static func fallbackName(_ key: String) -> String {
        let last = (key as NSString).lastPathComponent
        return last.lowercased().hasSuffix(".app") ? String(last.dropLast(4)) : last
    }

    /// Groups processes into rows; the processor share comes from the sample
    /// before (a process that wasn't there then counts as 0 the first time).
    public static func group(before: [ProcID: UInt64], now: [ProcSample], elapsedNs: UInt64, cpus: Int, names: [String: String] = [:]) -> [TaskRow] {
        var rows: [String: TaskRow] = [:]
        for p in now where !p.path.isEmpty {
            let app = appFolder(p.path)
            let key = app ?? p.path
            let cpu = before[p.id].map { cpuPercent(before: $0, now: p.cpuNs, elapsedNs: elapsedNs, cpus: cpus) } ?? 0
            // (In place: taken out and put back, the list of an app's processes was copied for each of them.)
            var row = rows.removeValue(forKey: key) ?? TaskRow(key: key, name: names[key] ?? fallbackName(key), pids: [], cpu: 0, memory: 0, isApp: app != nil)
            row.pids.append(p.pid)
            row.cpu = min(100, row.cpu + cpu)
            row.memory += p.memory
            rows[key] = row
        }
        return Array(rows.values)
    }

    /// How well `name` matches what was typed (`q`, already `folded`): 0 from its start, 1 from the
    /// start of one of its words, 2 anywhere, 3 its letters in order; nil: not at all.
    static func matchScore(_ name: String, _ q: String) -> Int? {
        guard !q.isEmpty else { return nil }
        let name = name.folded
        if name.hasPrefix(q) { return 0 }
        if name.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).contains(where: { $0.hasPrefix(q) }) { return 1 }
        if name.contains(q) { return 2 }
        var rest = Substring(name)
        for c in q where !c.isWhitespace {
            guard let at = rest.firstIndex(of: c) else { return nil }
            rest = rest[rest.index(after: at)...]
        }
        return 3
    }

    /// Of every row, the `n` that match what was typed best; equal matches, the bigger first.
    public static func find(_ rows: [TaskRow], _ typed: String, _ n: Int = most) -> [TaskRow] {
        let q = typed.trimmingCharacters(in: .whitespaces).folded
        let found: [(Int, TaskRow)] = rows.compactMap { r in
            let scores = [matchScore(r.name, q), matchScore(fallbackName(r.key), q)].compactMap { $0 }
            return scores.min().map { ($0, r) }
        }
        return found.sorted { a, b in (a.0, b.1.memory, a.1.key) < (b.0, a.1.memory, b.1.key) }.prefix(n).map { $0.1 }
    }

    /// The first `n` rows by processor or memory; apps before bare programs when all else is equal.
    public static func top(_ rows: [TaskRow], by sort: SortBy, _ n: Int = most) -> [TaskRow] {
        let sorted = rows.sorted { a, b in
            if sort == .cpu, a.cpu != b.cpu { return a.cpu > b.cpu }
            if a.memory != b.memory { return a.memory > b.memory }
            return a.key < b.key
        }
        return Array(sorted.prefix(n))
    }

    /// "512 MB", "1.5 GB".
    public static func memoryText(_ bytes: UInt64) -> String {
        bytes < 1024 * mib ? "\(bytes / mib) MB" : String(format: "%.1f GB", Double(bytes) / Double(1024 * mib))
    }

    /// "12 KB/s", "1.5 MB/s".
    public static func rateText(_ bytesPerSecond: UInt64) -> String {
        if bytesPerSecond < mib { return "\(bytesPerSecond / 1024) KB/s" }
        if bytesPerSecond < 1024 * mib { return String(format: "%.1f MB/s", Double(bytesPerSecond) / Double(mib)) }
        return String(format: "%.1f GB/s", Double(bytesPerSecond) / Double(1024 * mib))
    }

    /// How much was counted between two readings of a counter that may start again from zero.
    public static func delta(_ before: UInt64, _ now: UInt64) -> UInt64 {
        now >= before ? now - before : 0
    }
}

/// The last readings of one measure, for a sparkline.
public struct History: Equatable {
    private var values: [Double] = []

    public init() {}

    /// Adds a reading. The first one fills the whole history, so the graph
    /// spans its tile from the moment the tab opens.
    public mutating func push(_ v: Double) {
        if values.isEmpty { values = Array(repeating: v, count: TaskLogic.history - 1) }
        if values.count == TaskLogic.history { values.removeFirst() }
        values.append(v)
    }

    /// Points from 0 to 1, scaled to the larger of the peak and `floor`.
    public func points(floor: Double) -> [Double] {
        let peak = values.reduce(floor, max)
        return values.map { peak > 0 ? $0 / peak : 0 }
    }
}

/// Where ending an app stands.
public enum EndState: Equatable {
    case idle
    /// Asked for; waits for "End".
    case confirm(key: String)
    /// The app was asked to quit.
    case closing(key: String, sinceMs: Int)
    /// It is still there: "Force end" is offered.
    case offerForce(key: String)
    case done

    /// The row the flow is about, if any.
    public var target: String? {
        switch self {
        case .confirm(let key), .closing(let key, _), .offerForce(let key): return key
        case .idle, .done: return nil
        }
    }
}

public enum EndEvent: Equatable {
    case request(String)
    case confirm
    case force
    case cancel
    case tick
    case allExited
}

public extension EndState {
    func step(_ event: EndEvent, nowMs: Int) -> EndState {
        switch (self, event) {
        case (_, .cancel): return .idle
        case (_, .request(let key)): return .confirm(key: key)
        case (.confirm(let key), .confirm): return .closing(key: key, sinceMs: nowMs)
        case (.closing(let key, let since), .tick) where nowMs - since >= TaskLogic.forceAfterMs: return .offerForce(key: key)
        case (.offerForce(let key), .force): return .closing(key: key, sinceMs: nowMs)
        case (.closing, .allExited), (.offerForce, .allExited): return .done
        case (.done, .tick): return .idle
        default: return self
        }
    }
}
