// Whether the island should be hidden or normal, what size it rests at, and
// how long the pointer has to stay on it. Pure logic; the AppKit side lives
// in ConduKit's IslandController.

import Foundation

public enum Presence: Equatable {
    /// Not shown at all (a fullscreen app, with `hide_in_fullscreen`).
    case hidden
    case normal
}

public enum PresenceRules {
    /// Decides how the island shows given what is on its screen.
    public static func presence(fullscreen: Bool, paused: Bool, cfg: IslandConfig) -> Presence {
        if paused { return .hidden }
        return fullscreen && cfg.hideInFullscreen ? .hidden : .normal
    }

    /// The size the island takes while closed; `live` is whether something
    /// (music) is going on, and `musicLine` keeps the thin line through it.
    public static func restSize(live: Bool, idle: Idle, musicLine: Bool, musicTitle: Bool) -> SizeClass {
        if !live {
            switch idle {
            case .line, .hidden: return .slim
            case .clock: return .idle
            case .pill: return .collapsed
            }
        }
        if musicLine { return .slim }
        return musicTitle ? .music : .collapsed
    }

    /// Whether the island in `size` is not drawn at all: nothing is going on
    /// and that should show nothing. Its window stays where the thin line is,
    /// so pointing there opens it.
    public static func unseen(_ size: SizeClass, live: Bool, idle: Idle) -> Bool {
        size == .slim && !live && idle == .hidden
    }

    /// The area that counts as "on the island" while it is open: its rectangle
    /// plus the strip above it up to the screen's top edge, so resting there
    /// doesn't close it.
    public static func hoverZone(_ island: Rect) -> Rect {
        Rect(x: island.x, y: min(0, island.y), w: island.w, h: island.maxY - min(0, island.y))
    }

    /// The area that counts as "on" the closed island. A thin line is hard to
    /// hit, so it catches the pointer in a strip at least `catchH` tall and
    /// `catchW` wide.
    public static func catchZone(_ island: Rect, catchW: Double = 120, catchH: Double = 6) -> Rect {
        let w = max(island.w, catchW), h = max(island.h, catchH)
        return Rect(x: island.midX - w / 2, y: island.y, w: w, h: h)
    }
}

/// Tracks how long the pointer has rested on the closed island.
public struct HoverDwell {
    private var since: UInt64?
    private var fired = false
    /// Set after the island closes: the pointer must leave before it can open
    /// again (otherwise a pointer resting on the closed island would reopen
    /// it straight away, over and over).
    private var blocked = false

    public init() {}

    /// Feed the pointer state at `nowMs`; true once per stay, when the
    /// pointer has been inside for at least `delayMs`.
    public mutating func update(inside: Bool, nowMs: UInt64, delayMs: Int) -> Bool {
        if !inside {
            self = HoverDwell()
            return false
        }
        if blocked { return false }
        if since == nil { since = nowMs }
        if !fired, nowMs - (since ?? nowMs) >= UInt64(max(0, delayMs)) {
            fired = true
            return true
        }
        return false
    }

    public mutating func blockUntilLeave() {
        blocked = true
    }
}
