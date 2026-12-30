// Where the tabs of the open island stand: all of them, one click each. On a
// notch half of them stand on each side of it, otherwise they are one row.
// A tab's place depends on how many there are and on nothing else, so none of
// them moves when another is opened.

import Foundation

public enum TabRow {
    /// The widest a tab's place gets, however few there are.
    static let most = 34.0

    /// A place for each of `count` tabs in `rooms`: the two sides of a notch, or one row.
    public static func places(_ count: Int, _ rooms: [Rect]) -> [Rect] {
        guard count > 0, let first = rooms.first, let last = rooms.last else { return [] }
        func fill(_ room: Rect, _ n: Int, from x: (Double) -> Double) -> [Rect] {
            guard n > 0 else { return [] }
            let cell = min(most, room.w / Double(n)), left = x(cell * Double(n))
            return (0..<n).map { Rect(x: left + Double($0) * cell, y: room.y, w: cell, h: room.h) }
        }
        guard rooms.count > 1 else { return fill(first, count) { first.x + (first.w - $0) / 2 } }
        // They keep to the island's ends. An odd one goes to the right.
        let half = max(1, count / 2)
        return fill(first, half) { _ in first.x } + fill(last, count - half) { last.maxX - $0 }
    }
}
