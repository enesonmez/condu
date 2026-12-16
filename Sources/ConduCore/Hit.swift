// Clickable regions recorded while drawing, and hit testing (pure).
//
// While a tab draws, it says "this rectangle does that" for everything that
// can be clicked. A click is then matched against the list, last drawn first.
// The end-to-end tests press the same regions by name, so they go the way a
// real click goes.

import Foundation

/// What a click means: a name, and what it is about ("delete", "note-42").
public struct Action: Hashable, CustomStringConvertible {
    public let id: String
    public let arg: String

    public init(_ id: String, _ arg: String = "") {
        self.id = id
        self.arg = arg
    }

    public var description: String { arg.isEmpty ? id : "\(id):\(arg)" }

    /// From its written form, "id" or "id:arg".
    public init(parsing text: String) {
        if let colon = text.firstIndex(of: ":") {
            self.init(String(text[..<colon]), String(text[text.index(after: colon)...]))
        } else {
            self.init(text)
        }
    }
}

public struct HitRegion: Equatable {
    public var rect: Rect
    public var action: Action
    /// Whether the pointer lights it up; rows that only scroll don't.
    public var hover: Bool
    /// The radius of its highlight.
    public var radius: Double
    /// Whether it can be dragged out of the island (a file, a clipboard item).
    public var draggable: Bool

    public init(rect: Rect, action: Action, hover: Bool = true, radius: Double = 8, draggable: Bool = false) {
        self.rect = rect
        self.action = action
        self.hover = hover
        self.radius = radius
        self.draggable = draggable
    }
}

public struct HitMap: Equatable {
    public private(set) var regions: [HitRegion] = []
    private var clips: [Rect] = []

    public init() {}

    public mutating func clear() {
        regions.removeAll(keepingCapacity: true)
        clips.removeAll()
    }

    /// Regions added until `popClip` only count inside `rect` (a scrolling list).
    public mutating func pushClip(_ rect: Rect) {
        clips.append(rect)
    }

    public mutating func popClip() {
        if !clips.isEmpty { clips.removeLast() }
    }

    public mutating func add(_ region: HitRegion) {
        var r = region
        for clip in clips {
            let x0 = max(r.rect.x, clip.x), y0 = max(r.rect.y, clip.y)
            let x1 = min(r.rect.maxX, clip.maxX), y1 = min(r.rect.maxY, clip.maxY)
            r.rect = Rect(x: x0, y: y0, w: x1 - x0, h: y1 - y0)
        }
        if !r.rect.isEmpty { regions.append(r) }
    }

    /// The region at a point: the one drawn last wins, as it lies on top.
    public func at(_ x: Double, _ y: Double) -> HitRegion? {
        regions.last { $0.rect.contains(x, y) }
    }

    public func region(for action: Action) -> HitRegion? {
        regions.last { $0.action == action }
    }

    /// The first region whose action has this id, whatever it is about.
    public func region(id: String) -> HitRegion? {
        regions.first { $0.action.id == id }
    }
}
