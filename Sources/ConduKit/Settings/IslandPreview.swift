// The island as the settings make it, at the top of its page in Settings: open
// or closed, in its colours and sizes, on a made-up desktop. Its shape, its
// place, its row of tabs, its clock and its edge are drawn by the island's own
// code; only the song in it is made up.

import AppKit
import ConduCore

final class IslandPreview: NSView {
    var config: Config {
        didSet {
            needsDisplay = true
            told?(config)
        }
    }
    /// Told of every config it shows. Only the tests set it.
    var told: ((Config) -> Void)?
    var closed: Bool { didSet { needsDisplay = true } }
    private let theme: (Config) -> Theme
    private let resting: (IslandConfig) -> Idle
    private let screen: ScreenInfo

    init(_ config: Config, closed: Bool, on screen: ScreenInfo, resting: @escaping (IslandConfig) -> Idle, theme: @escaping (Config) -> Theme) {
        (self.config, self.closed, self.screen, self.resting, self.theme) = (config, closed, screen, resting, theme)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }

    override var isFlipped: Bool { true }

    private var size: SizeClass {
        closed ? PresenceRules.restSize(live: false, idle: resting(config.island), musicLine: false, musicTitle: false) : .expanded
    }

    override var wantsUpdateLayer: Bool { true }

    /// Drawn here into a picture. Left to AppKit, the graphics processor drew it, and kept 14 MB for that.
    override func updateLayer() {
        let scale = Double(window?.backingScaleFactor ?? 2)
        layer?.contents = Painter.picture(width: Double(bounds.width), height: Double(bounds.height), scale: scale, theme: theme(config)) { paint($0.ctx) }.image
    }

    private func paint(_ ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: 18, cornerHeight: 18, transform: nil))
        ctx.clip()
        desk(ctx)
        guard !(closed && config.island.idle == .hidden) else { return }

        let layout = Placement.layout(screen, config.island, size), r = layout.rect, theme = self.theme(config)
        // As large as it can be, and the same for every size that has the room: a wider island looks wider.
        let w = Double(bounds.width), h = Double(bounds.height)
        let scale = min(closed ? 1.25 : 0.6, (w - 24) / r.w, (h - 12) / r.maxY)
        ctx.translateBy(x: (w - r.w * scale) / 2, y: r.y * scale)
        ctx.scaleBy(x: scale, y: scale)
        let whole = Rect(x: 0, y: 0, w: r.w, h: r.h)
        let shape = IslandShape.path(whole, radius: layout.radius, shoulder: layout.shoulder, hanging: layout.hanging)
        ctx.addPath(shape)
        ctx.clip()
        ctx.setFillColor(theme.tint.cg)
        ctx.fill(whole.cg)
        let p = Painter(ctx: ctx, theme: theme, live: false)
        let notch = screen.hasNotch && layout.hanging
        if closed {
            if size == .idle { PopupDrawing.clock(p, layout, notch: notch, unread: 0) }
        } else {
            song(p, layout)
            Tabs.draw(p, layout.tabRooms, config.panelOrder, active: .music, badges: [:])
            IslandEdge.draw(ctx, EdgeRequest(value: 0.29, action: nil, color: nil), theme: theme, whole, radius: layout.radius, shoulder: layout.shoulder, hanging: layout.hanging)
        }
        // The screen has no pixels there.
        if notch { p.fill(Rect(x: screen.notchX - r.x, y: -8, w: screen.notchWidth, h: screen.notchHeight + 8), RGBA(0, 0, 0), radius: 8) }
    }

    /// An evening sky over three hills.
    private func desk(_ ctx: CGContext) {
        let w = bounds.width, h = bounds.height
        ctx.setFillColor(RGBA(0x25, 0x35, 0x6B).cg)
        ctx.fill(bounds)
        for (left, up, down, right, color) in [(0.47, 0.28, 0.73, 0.41, RGBA(0x7A, 0x4E, 0x8C)), (0.70, 0.47, 0.90, 0.63, RGBA(0x4C, 0x3E, 0x86)),
                                               (0.90, 0.73, 1.0, 0.83, RGBA(0x1F, 0x5F, 0x86))] {
            let hill = CGMutablePath()
            hill.move(to: CGPoint(x: 0, y: h * left))
            hill.addCurve(to: CGPoint(x: w, y: h * right), control1: CGPoint(x: w * 0.4, y: h * up), control2: CGPoint(x: w * 0.6, y: h * down))
            hill.addLine(to: CGPoint(x: w, y: h))
            hill.addLine(to: CGPoint(x: 0, y: h))
            ctx.addPath(hill)
            ctx.setFillColor(color.cg)
            ctx.fillPath()
        }
    }

    /// A song, laid out as the Music tab does it.
    private func song(_ p: Painter, _ layout: IslandLayout) {
        let ground = layout.tabGround, body = layout.tabBody, side = min(ground.h, ground.w * 0.42)
        let cover = Rect(x: ground.x, y: ground.y, w: side, h: ground.h)
        p.fill(cover, RGBA(0x4F, 0x83, 0xA8))
        p.circle(cover.x + side * 0.5, cover.y + cover.h * 0.38, side * 0.17, RGBA(0xC8, 0xC0, 0xFF))
        p.polygon([(cover.x, cover.maxY), (cover.x, cover.y + cover.h * 0.72), (cover.x + side * 0.45, cover.y + cover.h * 0.62), (cover.maxX, cover.y + cover.h * 0.8),
                   (cover.maxX, cover.maxY)], RGBA(0x2F, 0x64, 0x70))
        // It fades into the island, as covers do there.
        if let fade = CGGradient(colorsSpace: nil, colors: [p.theme.tint.alpha(0).cg, p.theme.tint.cg] as CFArray, locations: [0.6, 1]) {
            p.ctx.saveGState()
            p.ctx.clip(to: cover.cg)
            p.ctx.drawLinearGradient(fade, start: CGPoint(x: cover.x, y: 0), end: CGPoint(x: cover.maxX, y: 0), options: [])
            p.ctx.restoreGState()
        }
        let x = cover.maxX + 8, w = body.maxX - x
        p.text("Paper Boats", in: Rect(x: x, y: body.y, w: w, h: 36), size: 30, weight: .heavy, round: true)
        p.text("The Lanterns", in: Rect(x: x, y: body.y + 38, w: w, h: 22), size: 15, weight: .medium, color: p.accent)
        let y = body.maxY - 58
        p.symbol("backward.fill", in: Rect(x: x, y: y, w: 26, h: 30), size: 17)
        p.symbol("pause.fill", in: Rect(x: x + 42, y: y, w: 30, h: 30), size: 25, color: p.accent)
        p.symbol("forward.fill", in: Rect(x: x + 88, y: y, w: 26, h: 30), size: 17)
        p.text("1:01", in: Rect(x: x, y: body.maxY - 18, w: 60, h: 16), size: 11.5, weight: .semibold, color: p.subtext, digits: true)
        p.text("-2:33", in: Rect(x: body.maxX - 60, y: body.maxY - 18, w: 60, h: 16), size: 11.5, weight: .semibold, color: p.subtext, align: .right, digits: true)
    }
}
