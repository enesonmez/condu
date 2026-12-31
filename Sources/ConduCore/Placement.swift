// Pure island geometry: where the island sits on a screen and how large it is
// in each state.
//
// Nothing here names a Mac model. A screen says what it has (a notch of some
// size, a menu bar of some height) and the island fits itself to that, so a
// Mac that comes out next year is placed as well as the ones there are now:
//
//   - A screen with a notch (MacBook Pro 14"/16" from 2021, MacBook Air from
//     M2): the closed island is the notch, made wider. What it shows sits in
//     the two "ears" beside the notch, never under it. Opened, it grows
//     downwards out of the notch.
//   - A screen without one (MacBook Air/Pro 13" M1, iMac, Mac mini, Mac
//     Studio, Mac Pro, every external display): a pill hanging from the
//     middle of the top edge, as tall as the menu bar.

import Foundation

/// What a screen is like. Lengths are points; `notchX` counts from the screen's left edge.
public struct ScreenInfo: Equatable {
    public var id: String
    public var width: Double
    public var height: Double
    public var notchX: Double
    public var notchWidth: Double
    public var notchHeight: Double
    public var menuBarHeight: Double
    public var scale: Double
    public var isPrimary: Bool

    public init(id: String, width: Double, height: Double, notchX: Double = 0, notchWidth: Double = 0,
                notchHeight: Double = 0, menuBarHeight: Double = 24, scale: Double = 2,
                isPrimary: Bool = true) {
        self.id = id
        self.width = width
        self.height = height
        self.notchX = notchX
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        self.menuBarHeight = menuBarHeight
        self.scale = scale
        self.isPrimary = isPrimary
    }

    public var hasNotch: Bool { notchWidth > 0 && notchHeight > 0 }

    /// The line the island is centred on: the notch's middle, else the screen's.
    public var centreX: Double { hasNotch ? notchX + notchWidth / 2 : width / 2 }
}

/// Which size the island is showing.
public enum SizeClass: String, CaseIterable {
    /// A thin line at the very top edge; on a notch, the notch itself.
    case slim
    /// The notch itself with only the edge below it: something goes on, and the menu bar needs the room beside.
    case edge
    /// Closed with nothing going on: just the time and the day.
    case idle
    case collapsed
    /// Closed while music plays, wider for the song's title and artist.
    case music
    /// A brief small popup: an icon with a level or one word.
    case level
    /// A brief popup with two lines of text (a notification).
    case popup
    case expanded

    public var isClosed: Bool { self == .slim || self == .edge || self == .idle || self == .collapsed || self == .music }
}

/// Where the island is and what room it has, for one size on one screen.
public struct IslandLayout: Equatable {
    /// On the screen, origin at the screen's top left. Includes the shoulders.
    public var rect: Rect
    /// The width of each curved piece where a hanging island meets the top edge.
    public var shoulder: Double
    public var radius: Double
    /// Height at the top that the notch covers. Beside it stand the tabs of the open island, and nothing else.
    public var topInset: Double
    /// Room beside the notch (or the two halves of a pill), in the island's own coordinates.
    public var leftEar: Rect
    public var rightEar: Rect
    /// Whether the island hangs from the edge (square on top) or floats (round all over).
    public var hanging: Bool

    /// The island without its shoulders, in its own coordinates.
    public var body: Rect { Rect(x: shoulder, y: 0, w: rect.w - 2 * shoulder, h: rect.h) }

    /// Nothing but the edge has room (`SizeClass.edge`).
    public var onlyEdge: Bool { leftEar.w < 1 }

    /// Where a tab draws: the body below the notch.
    public var content: Rect { Rect(x: shoulder, y: topInset, w: rect.w - 2 * shoulder, h: rect.h - topInset) }

    /// Where the open island's tabs stand: on both sides of the notch, else in a row at the top.
    public var tabRooms: [Rect] {
        guard topInset > 0 else { return [Rect(x: shoulder + 10, y: 1, w: rect.w - 2 * shoulder - 20, h: Placement.tabRowH - 2)] }
        return [Rect(x: leftEar.x + 10, y: 0, w: leftEar.w - 16, h: leftEar.h), Rect(x: rightEar.x + 6, y: 0, w: rightEar.w - 16, h: rightEar.h)]
    }

    /// All of the open island below its tabs, from side to side: what a tab may put behind what it draws.
    public var tabGround: Rect {
        let top = topInset > 0 ? topInset : Placement.tabRowH
        return Rect(x: shoulder, y: top, w: rect.w - 2 * shoulder, h: rect.h - top)
    }

    /// Where the open tab draws: the same with some air around it.
    public var tabBody: Rect {
        let g = tabGround
        return Rect(x: g.x + 14, y: g.y + 8, w: g.w - 28, h: g.h - 22)
    }
}

public enum Placement {
    public static let shoulder = 12.0
    /// The height of the open island's row of tabs where no notch gives them room beside it.
    public static let tabRowH = 34.0
    public static let openWidthMin = 520.0
    public static let slimHMin = 2.0
    public static let slimHMax = 12.0
    static let levelSize = (w: 230.0, h: 38.0)
    static let popupSize = (w: 380.0, h: 60.0)
    static let idleWidth = 148.0
    static let idleHeight = 30.0
    public static let musicTitleW = 150.0
    /// Room for the time or the day beside a notch.
    static let notchIdleEar = 62.0
    /// Room for a cover or an equaliser beside a notch.
    public static let notchEar = 40.0
    static let notchLevelEar = 92.0
    /// How far the closed island reaches below a notch while its edge shows a song or a timer: behind the notch
    /// itself the screen has no pixels, and most of the line would be there.
    static let edgeH = 3.0
    /// Edge of the screen the open island keeps free on each side.
    static let screenMargin = 8.0

    public static func hangs(_ cfg: IslandConfig) -> Bool { cfg.shape != .floating }

    public static func shoulder(_ cfg: IslandConfig, _ size: SizeClass) -> Double {
        hangs(cfg) && size != .slim ? shoulder : 0
    }

    /// The height of the closed island: the notch's, the menu bar's, or the configured one.
    public static func closedHeight(_ screen: ScreenInfo, _ cfg: IslandConfig) -> Double {
        guard hangs(cfg) else { return cfg.collapsedH }
        if screen.hasNotch { return screen.notchHeight }
        // A hidden menu bar says 0: then the configured height, kept modest.
        return screen.menuBarHeight >= 20 ? min(screen.menuBarHeight, 40) : min(cfg.collapsedH, 30)
    }

    /// Width and height for a size, shoulders included.
    public static func size(_ screen: ScreenInfo, _ cfg: IslandConfig, _ size: SizeClass) -> (w: Double, h: Double) {
        let s = shoulder(cfg, size)
        let closedH = closedHeight(screen, cfg)
        let notch = screen.hasNotch && hangs(cfg)
        let openW = max(cfg.expandedW, openWidthMin)
        let most = max(openWidthMin, screen.width - 2 * screenMargin)
        var w: Double, h: Double
        switch size {
        case .slim:
            if notch { (w, h) = (screen.notchWidth, screen.notchHeight) } else { (w, h) = (cfg.slimW, clamp(cfg.slimH, slimHMin, slimHMax)) }
        case .edge:
            (w, h) = ((notch ? screen.notchWidth : cfg.slimW) + 2 * s, closedH + (notch ? edgeH : 0))
        case .idle:
            if notch { (w, h) = (screen.notchWidth + 2 * notchIdleEar + 2 * s, closedH) } else { (w, h) = (min(idleWidth + 2 * s, cfg.collapsedW), min(idleHeight, closedH)) }
        case .collapsed:
            if notch { (w, h) = (screen.notchWidth + 2 * notchEar + 2 * s, closedH + edgeH) } else { (w, h) = (cfg.collapsedW, closedH) }
        case .music:
            if notch { (w, h) = (screen.notchWidth + 2 * (notchEar + musicTitleW / 2) + 2 * s, closedH + edgeH) } else { (w, h) = (min(cfg.collapsedW + musicTitleW, openW), closedH) }
        case .level:
            if notch { (w, h) = (screen.notchWidth + 2 * notchLevelEar + 2 * s, closedH) } else { (w, h) = (min(levelSize.w + 2 * s, openW), max(levelSize.h, closedH)) }
        case .popup:
            let top = notch ? screen.notchHeight : 0
            (w, h) = (min(max(popupSize.w + 2 * s, notch ? screen.notchWidth + 2 * notchEar + 2 * s : 0), openW), top + popupSize.h)
        case .expanded:
            // (On a notch the tabs stand beside it: their row is not needed below.)
            (w, h) = (openW, notch ? screen.notchHeight + cfg.expandedH - tabRowH : cfg.expandedH)
        }
        return (min(w, most), min(h, max(40, screen.height - max(screenMargin, top(screen, cfg, size)) - screenMargin)))
    }

    /// Hanging: flush with the top edge. Floating: below the menu bar (or the notch).
    static func top(_ screen: ScreenInfo, _ cfg: IslandConfig, _ size: SizeClass) -> Double {
        hangs(cfg) || size == .slim ? 0 : max(screen.menuBarHeight, screen.notchHeight) + cfg.topOffset
    }

    public static func layout(_ screen: ScreenInfo, _ cfg: IslandConfig, _ size: SizeClass) -> IslandLayout {
        let (w, h) = Placement.size(screen, cfg, size)
        let hanging = hangs(cfg)
        let s = shoulder(cfg, size)
        let notch = screen.hasNotch && hanging

        // Centred on the notch, but never off the screen.
        var left = (screen.centreX - w / 2).rounded()
        left = clamp(left, 0, max(0, screen.width - w))
        let rect = Rect(x: left, y: top(screen, cfg, size), w: w, h: h)

        let bodyH = h - (size.isClosed || size == .level ? 0 : (notch ? screen.notchHeight : 0))
        let r = size.isClosed ? cfg.radiusCollapsed : cfg.radiusExpanded
        let radius = max(0, min(r, bodyH / 2, (w - 2 * s) / 2))

        let topInset = notch && !size.isClosed && size != .level ? screen.notchHeight : 0
        let earH = notch ? screen.notchHeight : h
        var leftEar: Rect, rightEar: Rect
        if notch {
            // The notch's edges in the island's own coordinates.
            let nl = screen.notchX - left, nr = nl + screen.notchWidth
            leftEar = Rect(x: s, y: 0, w: max(0, nl - s), h: earH)
            rightEar = Rect(x: nr, y: 0, w: max(0, w - s - nr), h: earH)
        } else {
            let half = (w - 2 * s) / 2
            leftEar = Rect(x: s, y: 0, w: half, h: earH)
            rightEar = Rect(x: s + half, y: 0, w: half, h: earH)
        }
        return IslandLayout(rect: rect, shoulder: s, radius: radius, topInset: topInset, leftEar: leftEar,
                            rightEar: rightEar, hanging: hanging)
    }

    /// The closed size that leaves free what the menu bar shows (`taken`: the front app's menus and the icons, on
    /// the screen from its top left): `size` itself, for music the one without the title, else the thin line, which
    /// on a notch is the notch itself (with the edge below it while something goes on: `live`). Popups and the open island cover them for as long as they last. Only the
    /// body counts: a shoulder may touch the room macOS leaves around a menu's name (seen with VS Code's last one).
    public static func roomy(_ size: SizeClass, _ screen: ScreenInfo, _ cfg: IslandConfig, taken: [Rect], live: Bool = false) -> SizeClass {
        guard size.isClosed, size != .slim else { return size }
        let tries = size == .music ? [SizeClass.music, .collapsed] : [size]
        return tries.first { s in
            let l = layout(screen, cfg, s), body = l.body.offset(dx: l.rect.x, dy: l.rect.y)
            return !taken.contains(where: body.intersects)
        } ?? (live && screen.hasNotch && hangs(cfg) ? .edge : .slim)
    }

    /// Which screen the island goes on.
    ///
    /// - follow: the screen the pointer is on;
    /// - primary: the main screen;
    /// - fixed: the screen named in `fixed`, else the main one.
    public static func pickScreen(_ screens: [ScreenInfo], mode: FollowMode, fixed: String?, pointerOn: String?) -> ScreenInfo? {
        guard !screens.isEmpty else { return nil }
        let primary = screens.first(where: \.isPrimary) ?? screens[0]
        switch mode {
        case .primary: return primary
        case .fixed: return screens.first(where: { $0.id == fixed }) ?? primary
        case .follow: return screens.first(where: { $0.id == pointerOn }) ?? primary
        }
    }
}
