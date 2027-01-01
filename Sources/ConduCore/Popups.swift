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
    /// A sound goes with it when it shows.
    public var sound: Bool
    /// Shown even while an app in full screen hides the island: the answer to a key the user pressed.
    public var overFullscreen = false
    /// When what it tells of begins (minutes of local time since 1970): how long that still is, is worked out when it is
    /// drawn, so it stays true of one that had to wait.
    public var starts: Int?
    /// The tab it leads to counts it as unread itself: the Notifications list it, and don't count it again.
    public var counted = false
    /// Something has run out and waits for an answer.
    public var over = false
    /// Stays this long and not as long as the settings say: one that waits for the user to do something.
    public var staysMs: Int?

    public init(kind: Kind, symbols: [String], title: String, body: String = "", action: Action? = nil,
                canWait: Bool = false, key: String = "", sound: Bool = false) {
        self.kind = kind
        self.symbols = symbols
        self.title = title
        self.body = body
        self.action = action
        self.canWait = canWait
        self.key = key.isEmpty ? title : key
        self.sound = sound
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
    /// the Mac locked: then it is dropped, unless it can wait. `onlyFullscreen` is whether nothing but
    /// an app in full screen makes it so. True when what shows has changed.
    @discardableResult
    public mutating func push(_ p: Popup, nowMs: UInt64, busy: Bool, onlyFullscreen: Bool = false) -> Bool {
        if busy, !(onlyFullscreen && p.overFullscreen) {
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

    /// How long one stays: text three times as long as a level.
    private static func stay(_ p: Popup, _ durationMs: Int) -> Double { p.staysMs.map(Double.init) ?? Double(durationMs) * (p.size == .popup ? 3 : 1) }

    /// Call when time has passed or the island became free. True when what shows has changed.
    @discardableResult
    public mutating func tick(nowMs: UInt64, durationMs: Int, busy: Bool, onlyFullscreen: Bool = false) -> Bool {
        var changed = false
        if let c = current {
            let busy = busy && !(onlyFullscreen && c.overFullscreen)
            let stay = PopupQueue.stay(c, durationMs)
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
    public func msLeft(nowMs: UInt64, durationMs: Int) -> Int? {
        guard let c = current else { return nil }
        return max(0, Int(PopupQueue.stay(c, durationMs)) - Int(nowMs - min(nowMs, since)))
    }
}
