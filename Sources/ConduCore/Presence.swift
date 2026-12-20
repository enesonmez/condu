// Whether the island should be hidden or normal, what size it rests at, and
// how long the pointer has to stay on it. Pure logic; the AppKit side lives
// in ConduKit's IslandController.

import Foundation

public enum Presence: Equatable {
    /// Not shown at all (a fullscreen app, with `hide_in_fullscreen`).
    case hidden
    case normal
}

/// A window on the screen, as far as it matters to the island: what it is and where, never what it is called.
public struct SeenWindow: Equatable {
    public enum Kind { case app, menuBar, fullscreenBackdrop }
    public var kind: Kind
    /// From the top left of the main screen.
    public var rect: Rect

    public init(_ kind: Kind, _ rect: Rect) {
        self.kind = kind
        self.rect = rect
    }
}

public enum PresenceRules {
    /// Whether an app has the screen at `area` to itself.
    public static func isFullscreen(_ windows: [SeenWindow], on area: Rect) -> Bool {
        let here = windows.filter { $0.rect.intersects(area) && $0.rect.w >= area.w - 2 }
        // macOS' own sign of it. The menu bar is none: under a notch its window stays in full screen.
        if here.contains(where: { $0.kind == .fullscreenBackdrop }) { return true }
        // Under a notch a fullscreen window starts below it.
        let covered = here.contains {
            $0.kind == .app && $0.rect.maxY >= area.maxY - 2 && $0.rect.y <= area.y + 40 && $0.rect.h >= area.h - 40
        }
        return covered && !here.contains { $0.kind == .menuBar && $0.rect.y <= area.y + 1 }
    }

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
