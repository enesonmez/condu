// How things move: a spring for the island's size, a glide for scrolling,
// and the clock everything reads the time from.

import Foundation

/// A damped spring towards a target. Stepped only while something moves.
public struct Spring: Equatable {
    public var value: Double
    public var velocity = 0.0
    public var target: Double
    /// How stiff it is; higher is faster.
    public var stiffness: Double
    /// 1 never overshoots; less than 1 bounces a little.
    public var damping: Double

    public init(_ value: Double, stiffness: Double = 320, damping: Double = 0.82) {
        self.value = value
        self.target = value
        self.stiffness = stiffness
        self.damping = damping
    }

    public var settled: Bool {
        abs(target - value) < 0.05 && abs(velocity) < 0.5
    }

    public mutating func jump(to v: Double) {
        value = v
        target = v
        velocity = 0
    }

    /// Moves on by `dt` seconds. Long steps are cut into short ones so a
    /// stalled frame can't throw it off.
    public mutating func step(_ dt: Double) {
        var left = min(max(dt, 0), 0.1)
        let c = 2 * damping * stiffness.squareRoot()
        while left > 0 {
            let h = min(left, 1.0 / 240)
            let a = stiffness * (target - value) - c * velocity
            velocity += a * h
            value += velocity * h
            left -= h
        }
        if settled { value = target; velocity = 0 }
    }
}

/// A scroll position that glides to where the wheel wants it and stays within its limits.
public struct Scroll: Equatable {
    public private(set) var spring = Spring(0, stiffness: 260, damping: 1)
    /// How far the content can scroll at most.
    public var limit = 0.0

    public init() {}

    public var offset: Double { clamp(spring.value, 0, max(0, limit)) }
    public var moving: Bool { !spring.settled }

    /// What the tab's content is like now: `content` high in a view `view` high.
    public mutating func fit(content: Double, view: Double) {
        limit = max(0, content - view)
        if spring.target > limit { spring.target = limit }
        if spring.value > limit { spring.value = limit }
    }

    public mutating func wheel(_ delta: Double) {
        spring.target = clamp(spring.target + delta, 0, max(0, limit))
    }

    public mutating func jump(to v: Double) {
        spring.jump(to: clamp(v, 0, max(0, limit)))
    }

    public mutating func step(_ dt: Double) {
        spring.step(dt)
    }

    /// Goes to where it is heading at once (pictures don't glide).
    public mutating func settle() {
        spring.jump(to: spring.target)
    }

    /// Scrolls just far enough that `row` (top, height) is in a view `view` high.
    public mutating func reveal(top: Double, height: Double, view: Double) {
        if top < spring.target { spring.target = max(0, top) } else if top + height > spring.target + view {
            spring.target = min(max(0, limit), top + height - view)
        }
    }
}

/// The time. Tests move it on instead of waiting.
public enum Now {
    /// Seconds added to the real clock (the end-to-end tests set this).
    public static var offset: TimeInterval = 0
    /// Seconds the Mac is said to have run already. A test that sets the clock back by days needs them on a Mac that
    /// was only just started: the time it has run would be less than nothing, and stand still.
    public static var ranBefore: TimeInterval = 0

    public static var date: Date { Date().addingTimeInterval(offset) }

    /// Milliseconds that only count up, for dwell times and animations.
    public static var uptimeMs: UInt64 { UInt64(max(0, ProcessInfo.processInfo.systemUptime + ranBefore + offset) * 1000) }
}
