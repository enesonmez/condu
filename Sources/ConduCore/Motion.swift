// How things move: a spring for the island's size, a glide for scrolling,
// and the clock everything reads the time from.

import Foundation

/// What the open island shows of its tab in one draw while it moves to its size. The tab fades in and does
/// not change meanwhile; drawn anew in every frame, opening took half as much processor time again (docs/footprint.md).
public enum MovingContent: Equatable {
    /// The tab draws, as when nothing moves.
    case drawn
    /// The tab draws into a picture, which this draw shows and the next frames can.
    case pictured
    /// The picture made before is shown.
    case kept

    /// `opening`: the island is open and not yet at its size. `tabMoves`: the tab asked for another frame at
    /// its last draw (a list gliding), so it draws in every one. `have`: there is a picture and nobody asked for
    /// a new draw since. `frame`: this draw is a frame of the movement. `samePointer`: the pointer is on what it
    /// was on when the picture was made.
    public static func rule(opening: Bool, tabMoves: Bool, have: Bool, frame: Bool, samePointer: Bool) -> MovingContent {
        guard opening, !tabMoves else { return .drawn }
        return have && frame && samePointer ? .kept : .pictured
    }
}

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

/// The island's shape on its way from one size to the next.
public struct ShapeAnim {
    public struct Shape: Equatable {
        public var rect: Rect
        public var radius: Double
        public var shoulder: Double

        public init(rect: Rect = .zero, radius: Double = 0, shoulder: Double = 0) {
            self.rect = rect
            self.radius = radius
            self.shoulder = shoulder
        }
    }

    private var x = Spring(0), y = Spring(0), w = Spring(0), h = Spring(0), radius = Spring(0), shoulder = Spring(0)
    public private(set) var from = Shape()
    public private(set) var goal = Shape()

    public init() {}

    public var current: Shape {
        Shape(rect: Rect(x: x.value, y: y.value, w: max(1, w.value), h: max(1, h.value)), radius: max(0, radius.value),
              shoulder: max(0, shoulder.value))
    }

    public var settled: Bool {
        x.settled && y.settled && w.settled && h.settled && radius.settled && shoulder.settled
    }

    public mutating func jump(to s: Shape) {
        from = s
        goal = s
        x.jump(to: s.rect.x)
        y.jump(to: s.rect.y)
        w.jump(to: s.rect.w)
        h.jump(to: s.rect.h)
        radius.jump(to: s.radius)
        shoulder.jump(to: s.shoulder)
    }

    public mutating func go(to s: Shape) {
        from = current
        goal = s
        x.target = s.rect.x
        y.target = s.rect.y
        w.target = s.rect.w
        h.target = s.rect.h
        radius.target = s.radius
        shoulder.target = s.shoulder
    }

    public mutating func step(_ dt: Double) {
        x.step(dt)
        y.step(dt)
        w.step(dt)
        h.step(dt)
        radius.step(dt)
        shoulder.step(dt)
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
