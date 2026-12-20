// Short popups (volume, mic, Caps Lock, Bluetooth, reminders, notifications),
// one at a time: levels and single words in a small pill, the rest with two
// lines of text.

import Foundation

public struct Popup: Equatable {
    public enum Kind: Equatable {
        /// An icon and a bar, 0 to 1 (volume).
        case level(Double)
        /// An icon and one word ("Muted", "Caps Lock on").
        case word
        /// An icon, a title and a line under it (a reminder, a notification).
        case message
    }

    public var kind: Kind
    public var symbols: [String]
    public var title: String
    public var body: String
    /// What a click on it does.
    public var action: Action?
    /// One that must be seen: shown afterwards when it can't be shown now.
    public var canWait: Bool
    /// Popups about the same thing replace each other (every step of the volume).
    public var key: String

    public init(kind: Kind, symbols: [String], title: String, body: String = "", action: Action? = nil,
                canWait: Bool = false, key: String = "") {
        self.kind = kind
        self.symbols = symbols
        self.title = title
        self.body = body
        self.action = action
        self.canWait = canWait
        self.key = key.isEmpty ? title : key
    }

    public var size: SizeClass {
        if case .message = kind { return .popup }
        return .level
    }
}

/// Which popup shows now and which wait. Pure: the caller says what time it is.
public struct PopupQueue: Equatable {
    public private(set) var current: Popup?
    public private(set) var waiting: [Popup] = []
    private var since: UInt64 = 0
    /// At most this many wait; older ones give way.
    static let waitingMost = 8

    public init() {}

    /// A new popup. `busy` is whether the island is open, hidden or paused, or
    /// the Mac locked: then it is dropped, unless it can wait. True when what shows has changed.
    @discardableResult
    public mutating func push(_ p: Popup, nowMs: UInt64, busy: Bool) -> Bool {
        if busy {
            if p.canWait { wait(p) }
            return false
        }
        if let c = current, c.key != p.key, c.canWait, !p.canWait {
            // A reminder is not pushed aside by a step of the volume.
            return false
        }
        if let c = current, c.key != p.key, p.canWait, c.canWait {
            wait(p)
            return false
        }
        current = p
        since = nowMs
        return true
    }

    private mutating func wait(_ p: Popup) {
        waiting.removeAll { $0.key == p.key }
        waiting.append(p)
        if waiting.count > PopupQueue.waitingMost { waiting.removeFirst() }
    }

    /// Call when time has passed or the island became free. `messageFactor`
    /// is how much longer text stays than a level. True when what shows has changed.
    @discardableResult
    public mutating func tick(nowMs: UInt64, durationMs: Int, busy: Bool, messageFactor: Double = 3) -> Bool {
        var changed = false
        if let c = current {
            let stay = c.size == .popup ? Double(durationMs) * messageFactor : Double(durationMs)
            if busy || Double(nowMs - min(nowMs, since)) >= stay {
                // One that must be seen and was cut short comes back later.
                if busy, c.canWait, Double(nowMs - min(nowMs, since)) < stay { waiting.insert(c, at: 0) }
                current = nil
                changed = true
            }
        }
        if current == nil, !busy, !waiting.isEmpty {
            current = waiting.removeFirst()
            since = nowMs
            changed = true
        }
        return changed
    }

    /// Takes the popup away at once (it was clicked).
    public mutating func dismiss() {
        current = nil
    }

    /// How long until `tick` has something to do, if anything shows.
    public func msLeft(nowMs: UInt64, durationMs: Int, messageFactor: Double = 3) -> Int? {
        guard let c = current else { return nil }
        let stay = c.size == .popup ? Double(durationMs) * messageFactor : Double(durationMs)
        return max(0, Int(stay) - Int(nowMs - min(nowMs, since)))
    }
}

/// How the app was started.
public struct LaunchOptions: Equatable {
    public var dataDir: String?
    /// The socket the end-to-end tests drive the app through. Never open otherwise.
    public var e2eSocket: String?
    /// The process of the Condu this one takes over from ("Restart Condu"): it is on its way out.
    public var replaces: Int32?
    public var openSettings = false
    public var showVersion = false
    public var showHelp = false
    public var unknown: [String] = []

    public init() {}

    public static func parse(_ args: [String]) -> LaunchOptions {
        var o = LaunchOptions()
        var i = 0
        while i < args.count {
            let a = args[i]
            switch a {
            case "--data-dir":
                i += 1
                if i < args.count { o.dataDir = args[i] } else { o.unknown.append(a) }
            case "--e2e":
                i += 1
                if i < args.count { o.e2eSocket = args[i] } else { o.unknown.append(a) }
            case "--replaces":
                i += 1
                if i < args.count, let pid = Int32(args[i]) { o.replaces = pid } else { o.unknown.append(a) }
            case "--settings": o.openSettings = true
            case "--version", "-v": o.showVersion = true
            case "--help", "-h": o.showHelp = true
            default:
                // macOS adds arguments of its own (-NSDocumentRevisionsDebugMode, -psn_…): not ours to judge.
                if !a.hasPrefix("-NS"), !a.hasPrefix("-psn"), !a.hasPrefix("-Apple") { o.unknown.append(a) } else if i + 1 < args.count, !args[i + 1].hasPrefix("-") { i += 1 }
            }
            i += 1
        }
        return o
    }

    public static let help = """
    Condu \(conduVersion)

      --data-dir <folder>   keep settings and history in this folder
      --settings            open Settings at the start
      --version             print the version
      --e2e <socket>        test mode: take commands from this socket
      --replaces <process>  take over from this Condu, which is quitting (Restart Condu)
    """
}
