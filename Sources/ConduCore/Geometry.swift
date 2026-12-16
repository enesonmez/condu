// Rectangles in points with the origin at the top left, as the island is laid
// out. AppKit's bottom-left origin is only met at the window (ConduKit).

import Foundation

public struct Rect: Equatable, Codable {
    public var x: Double
    public var y: Double
    public var w: Double
    public var h: Double

    public init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    public static let zero = Rect(x: 0, y: 0, w: 0, h: 0)

    public var maxX: Double { x + w }
    public var maxY: Double { y + h }
    public var midX: Double { x + w / 2 }
    public var midY: Double { y + h / 2 }
    public var isEmpty: Bool { w <= 0 || h <= 0 }

    public func contains(_ px: Double, _ py: Double) -> Bool {
        px >= x && px < x + w && py >= y && py < y + h
    }

    /// Smaller by `d` on every side, never below nothing.
    public func inset(_ d: Double) -> Rect {
        Rect(x: x + d, y: y + d, w: max(0, w - 2 * d), h: max(0, h - 2 * d))
    }

    public func inset(dx: Double, dy: Double) -> Rect {
        Rect(x: x + dx, y: y + dy, w: max(0, w - 2 * dx), h: max(0, h - 2 * dy))
    }

    public func offset(dx: Double, dy: Double) -> Rect {
        Rect(x: x + dx, y: y + dy, w: w, h: h)
    }

    public func union(_ o: Rect) -> Rect {
        let l = min(x, o.x), t = min(y, o.y)
        return Rect(x: l, y: t, w: max(maxX, o.maxX) - l, h: max(maxY, o.maxY) - t)
    }

    public func intersects(_ o: Rect) -> Bool {
        x < o.maxX && o.x < maxX && y < o.maxY && o.y < maxY
    }

    /// Whether `o` lies wholly inside, with `slack` points of tolerance.
    public func holds(_ o: Rect, slack: Double = 0.5) -> Bool {
        o.x >= x - slack && o.y >= y - slack && o.maxX <= maxX + slack && o.maxY <= maxY + slack
    }

    /// The first `n` points from the left, and what is left of it.
    public func cutLeft(_ n: Double) -> (Rect, Rect) {
        let c = min(max(0, n), w)
        return (Rect(x: x, y: y, w: c, h: h), Rect(x: x + c, y: y, w: w - c, h: h))
    }

    public func cutRight(_ n: Double) -> (Rect, Rect) {
        let c = min(max(0, n), w)
        return (Rect(x: maxX - c, y: y, w: c, h: h), Rect(x: x, y: y, w: w - c, h: h))
    }

    public func cutTop(_ n: Double) -> (Rect, Rect) {
        let c = min(max(0, n), h)
        return (Rect(x: x, y: y, w: w, h: c), Rect(x: x, y: y + c, w: w, h: h - c))
    }

    public func cutBottom(_ n: Double) -> (Rect, Rect) {
        let c = min(max(0, n), h)
        return (Rect(x: x, y: maxY - c, w: w, h: c), Rect(x: x, y: y, w: w, h: h - c))
    }

    /// `count` equal columns with `gap` between them.
    public func columns(_ count: Int, gap: Double = 0) -> [Rect] {
        guard count > 0 else { return [] }
        let cw = (w - gap * Double(count - 1)) / Double(count)
        return (0..<count).map { Rect(x: x + Double($0) * (cw + gap), y: y, w: cw, h: h) }
    }

    public func rows(_ count: Int, gap: Double = 0) -> [Rect] {
        guard count > 0 else { return [] }
        let rh = (h - gap * Double(count - 1)) / Double(count)
        return (0..<count).map { Rect(x: x, y: y + Double($0) * (rh + gap), w: w, h: rh) }
    }

    /// A box of `size` in the middle.
    public func centred(w cw: Double, h ch: Double) -> Rect {
        Rect(x: x + (w - cw) / 2, y: y + (h - ch) / 2, w: cw, h: ch)
    }
}

public func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T {
    min(max(v, lo), hi)
}
