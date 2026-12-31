// Painter: a small drawing toolkit over Core Graphics and Core Text.
//
// All coordinates are points with the origin at the top left of what is
// drawn. While a tab draws, it also says what can be clicked (`hit`) and
// where text is typed (`field`); the island's view carries those out. The
// same code draws into a picture without any window (`Painter.picture`),
// which is how the tests and the README's pictures look at a tab.

import AppKit
import ConduCore

public extension RGBA {
    var cg: CGColor {
        CGColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }

    var ns: NSColor {
        NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }

    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? NSColor.gray
        func byte(_ v: CGFloat) -> UInt8 { UInt8(clamp(v * 255, 0, 255).rounded()) }
        self.init(byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent), byte(c.alphaComponent))
    }
}

public extension Rect {
    var cg: CGRect { CGRect(x: x, y: y, width: w, height: h) }

    init(_ r: CGRect) {
        self.init(x: Double(r.origin.x), y: Double(r.origin.y), w: Double(r.width), h: Double(r.height))
    }
}

public enum TextAlign {
    case left, centre, right
}

public enum ButtonStyle {
    /// Words only; lights up under the pointer.
    case plain
    /// A soft filled pill.
    case soft
    /// Filled with the accent colour: the one thing to do here.
    case accent
}

/// Where a tab wants text to be typed. The view puts a real text field there.
public enum FieldStyle {
    case plain
    /// One large line, in the letters of a headline.
    case large
    /// Several lines, the first with something in it as their title.
    case titled

    static let titleSize = 20.0
}

public struct FieldRequest: Equatable {
    public var id: String
    public var rect: Rect
    public var text: String
    public var placeholder: String
    public var multiline: Bool
    public var size: Double
    public var focus: Bool
    public var style = FieldStyle.plain
}

/// Where the three bars of a song that plays stand on the closed island.
public struct RhythmRequest: Equatable {
    public var rect: Rect
    public var color: RGBA

    /// Bar `i` (0 to 2), `height` (0 to 1) of the way up.
    public func bar(_ i: Int, height: Double) -> Rect {
        let w = 3.0, gap = 2.5, x = rect.midX - (3 * w + 2 * gap) / 2
        return Rect(x: x + Double(i) * (w + gap), y: rect.maxY - rect.h * height, w: w, h: rect.h * height)
    }
}

/// How far along something is, shown on the island's own lower edge.
public struct EdgeRequest: Equatable {
    /// 0 to 1.
    public var value: Double
    /// What dragging along the edge does; nil when it only shows.
    public var action: Action?
    /// The accent colour, unless something is over and waits for an answer.
    public var color: RGBA?
}

/// A press on something a tab drew: where, and how far along a drag is.
public struct Press {
    public enum Phase { case down, drag, up }
    public var action: Action
    public var phase: Phase
    public var x: Double
    public var y: Double
    /// The region as it was drawn.
    public var rect: Rect

    /// How far along the region the pointer is, 0 at its left edge to 1 at its right.
    public var fraction: Double { rect.w > 0 ? clamp((x - rect.x) / rect.w, 0, 1) : 0 }
}

public final class Painter {
    public let ctx: CGContext
    public let theme: Theme
    /// False for pictures drawn without a window: text fields are then drawn as text.
    public let live: Bool
    public var hits = HitMap()
    public var fields: [FieldRequest] = []
    public var hovered: Action?
    public var pressed: Action?
    /// The pointer has stayed on it for a while: its name shows (`says`).
    public var rested = false
    /// The name of what the pointer is on, if it needs one, and where that is.
    public private(set) var saying: (name: String, at: Rect)?
    /// Seconds since the last frame while something moves, else 0.
    public var dt = 0.0
    /// Set by a tab that is still moving (a scroll gliding): it is drawn again soon.
    public private(set) var wantsFrame = false
    /// The moment the bars of a song are drawn at; nil draws them still.
    public var beat: Double? = 2.85
    /// The island stands still, so the bars are left to layers that move by
    /// themselves: `rhythm` then says where they go instead of drawing them.
    public var barsMoveAlone = false
    public private(set) var rhythm: RhythmRequest?
    /// What the island's edge shows, as the tab wants it: whoever draws the island draws it (`IslandEdge`).
    public private(set) var edge: EdgeRequest?
    /// What every overflow check compares against, when one is set.
    public var bounds: Rect?
    /// Drawn things that went outside `bounds`: the drawing tests fail on these.
    public private(set) var overflow: [String] = []

    public init(ctx: CGContext, theme: Theme, live: Bool) {
        self.ctx = ctx
        self.theme = theme
        self.live = live
    }

    public func requestFrame() {
        wantsFrame = true
    }

    /// Shows on the island's lower edge how far something is that goes on by itself, and only that.
    public func edge(_ value: Double, _ action: Action? = nil, color: RGBA? = nil) {
        edge = EdgeRequest(value: clamp(value, 0, 1), action: action, color: color)
    }

    /// The three bars that move while a song plays, in the middle of `r`.
    public func rhythm(in r: Rect) {
        let h = min(14, r.h - 8)
        let wanted = RhythmRequest(rect: Rect(x: r.midX - 7, y: r.midY - h / 2, w: 14, h: h), color: accent)
        if barsMoveAlone {
            rhythm = wanted
            return
        }
        for (i, b) in MusicLogic.bars(at: beat).enumerated() { fill(wanted.bar(i, height: b), wanted.color, radius: 1.5) }
    }

    // MARK: Colours

    public var text: RGBA { theme.text }
    public var subtext: RGBA { theme.subtext }
    public var accent: RGBA { theme.accent }
    /// The text colour, faint: for cards and highlights on any theme.
    public func veil(_ alpha: Double) -> RGBA {
        RGBA(theme.text.r, theme.text.g, theme.text.b, UInt8(clamp(alpha * 255, 0, 255)))
    }
    /// What is written on the accent colour.
    public var onAccent: RGBA { theme.accent.luminance > 0.55 ? RGBA(0x10, 0x10, 0x12) : .white }
    public static let red = RGBA(0xFF, 0x5A, 0x52)
    public static let green = RGBA(0x4C, 0xD9, 0x64)
    public static let orange = RGBA(0xFF, 0xA4, 0x5E)
    /// What is written on it.
    public static let onOrange = RGBA(0x2B, 0x16, 0x00)

    // MARK: Shapes

    private func path(_ r: Rect, _ radius: Double) -> CGPath {
        let rad = max(0, min(radius, r.w / 2, r.h / 2))
        return CGPath(roundedRect: r.cg, cornerWidth: rad, cornerHeight: rad, transform: nil)
    }

    public func fill(_ r: Rect, _ color: RGBA, radius: Double = 0) {
        guard !r.isEmpty, color.a > 0 else { return }
        ctx.setFillColor(color.cg)
        if radius <= 0 { ctx.fill(r.cg) } else {
            ctx.addPath(path(r, radius))
            ctx.fillPath()
        }
    }

    public func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ color: RGBA, width: Double = 1) {
        ctx.setStrokeColor(color.cg)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: x1, y: y1))
        ctx.addLine(to: CGPoint(x: x2, y: y2))
        ctx.strokePath()
    }

    /// A line through `points`, for graphs.
    public func polyline(_ points: [(x: Double, y: Double)], _ color: RGBA, width: Double = 1.5, fillBelow: Double? = nil) {
        guard points.count > 1 else { return }
        let p = CGMutablePath()
        p.move(to: CGPoint(x: points[0].x, y: points[0].y))
        for pt in points.dropFirst() { p.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
        if let base = fillBelow {
            let area = p.mutableCopy()!
            area.addLine(to: CGPoint(x: points[points.count - 1].x, y: base))
            area.addLine(to: CGPoint(x: points[0].x, y: base))
            area.closeSubpath()
            ctx.addPath(area)
            ctx.setFillColor(color.alpha(0.18).cg)
            ctx.fillPath()
        }
        ctx.addPath(p)
        ctx.setStrokeColor(color.cg)
        ctx.setLineWidth(width)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()
    }

    /// A filled shape with these corners.
    public func polygon(_ points: [(x: Double, y: Double)], _ color: RGBA) {
        guard points.count > 2 else { return }
        ctx.move(to: CGPoint(x: points[0].x, y: points[0].y))
        for pt in points.dropFirst() { ctx.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
        ctx.closePath()
        ctx.setFillColor(color.cg)
        ctx.fillPath()
    }

    public func circle(_ cx: Double, _ cy: Double, _ radius: Double, _ color: RGBA) {
        ctx.setFillColor(color.cg)
        ctx.fillEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
    }

    /// Part of a ring, clockwise from the top; `value` is 0 to 1.
    public func ring(_ cx: Double, _ cy: Double, _ radius: Double, value: Double, _ color: RGBA, width: Double = 4) {
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(veil(0.12).cg)
        ctx.addEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
        ctx.strokePath()
        let v = clamp(value, 0, 1)
        guard v > 0 else { return }
        ctx.setStrokeColor(color.cg)
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: radius, startAngle: -.pi / 2,
                   endAngle: -.pi / 2 + 2 * .pi * v, clockwise: false)
        ctx.strokePath()
    }

    /// Everything drawn in `body` stays inside `r`.
    public func clip(_ r: Rect, radius: Double = 0, _ body: () -> Void) {
        ctx.saveGState()
        ctx.addPath(path(r, radius))
        ctx.clip()
        hits.pushClip(r)
        body()
        hits.popClip()
        ctx.restoreGState()
    }

    // MARK: Text

    /// `round`: the system's rounded letters, for the one large thing a tab says.
    public static func font(_ size: Double, _ weight: NSFont.Weight = .regular, digits: Bool = false, round: Bool = false) -> NSFont {
        let key = FontKey(size: size, weight: weight.rawValue, digits: digits, round: round)
        fontLock.lock()
        defer { fontLock.unlock() }
        if let have = fonts[key] { return have }
        let made = make(size, weight, digits: digits, round: round)
        // (Sizes that are fitted to a text go in half steps; those fitted to an island being resized could go on for ever.)
        if fonts.count > 200 { fonts.removeAll() }
        fonts[key] = made
        return made
    }

    private struct FontKey: Hashable {
        let size: Double, weight: CGFloat, digits: Bool, round: Bool
    }
    /// Every text asks for its font, at every draw: making it anew was a tenth of the work.
    private static var fonts: [FontKey: NSFont] = [:]
    private static let fontLock = NSLock()

    private static func make(_ size: Double, _ weight: NSFont.Weight, digits: Bool, round: Bool) -> NSFont {
        let base = digits ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
        if round, let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) {
            return f
        }
        return base
    }

    public static func lineHeight(_ size: Double, _ weight: NSFont.Weight = .regular, round: Bool = false) -> Double {
        let f = font(size, weight, round: round)
        return Double(ceil(f.ascender - f.descender + f.leading))
    }

    /// The most of a text that is laid out, for each of its lines: what others wrote can be megabytes. No line is wider than
    /// the widest island, 1200 points, and that holds fewer than 600 of the narrowest letters ("i" at size 8).
    static let longestLine = 1000

    private func attributed(_ s: String, _ size: Double, _ weight: NSFont.Weight, _ color: RGBA, _ align: TextAlign,
                            _ lines: Int, _ digits: Bool, _ round: Bool) -> NSMutableAttributedString {
        let para = NSMutableParagraphStyle()
        para.alignment = align == .left ? .left : align == .centre ? .center : .right
        para.lineBreakMode = lines == 1 ? .byTruncatingTail : .byWordWrapping
        // Copied into a string of AppKit's own: to shorten a long text with "…" it is read letter by letter, which in one of
        // Swift's is several times slower once it has a letter like "ş".
        let a = NSMutableAttributedString()
        // (Counted in scalars: one letter can carry any number of accents. The cut is past all that shows.)
        a.mutableString.append(String(s.unicodeScalars.prefix(Painter.longestLine * lines)))
        a.addAttributes([
            .font: Painter.font(size, weight, digits: digits, round: round),
            .foregroundColor: color.ns,
            .paragraphStyle: para,
        ], range: NSRange(location: 0, length: a.length))
        return a
    }

    /// How much room `s` takes when it may be `width` wide.
    public func measure(_ s: String, size: Double = 13, weight: NSFont.Weight = .regular, width: Double = 10_000,
                        lines: Int = 1, digits: Bool = false, round: Bool = false) -> (w: Double, h: Double) {
        let a = attributed(s, size, weight, theme.text, .left, lines, digits, round)
        let lh = Painter.lineHeight(size, weight, round: round)
        // (Laid out, a line can be a point higher than its font says.)
        let most = (lh + 1) * Double(lines)
        let b = a.boundingRect(with: CGSize(width: width, height: most), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        return (min(width, Double(ceil(b.width))), lines == 1 ? lh : min(most, max(lh, Double(ceil(b.height)))))
    }

    /// The largest size up to `most` at which `s` is no wider than `w`.
    public func size(of s: String, upTo most: Double, in w: Double, weight: NSFont.Weight = .medium) -> Double {
        stride(from: most, to: 8, by: -0.5).first { measure(s, size: $0, weight: weight, digits: true).w <= w } ?? 8
    }

    /// Draws `s` inside `r`, centred vertically; too long a text ends in "…".
    public func text(_ s: String, in r: Rect, size: Double = 13, weight: NSFont.Weight = .regular, color: RGBA? = nil,
                     align: TextAlign = .left, lines: Int = 1, digits: Bool = false,
                     top: Bool = false, round: Bool = false, mark: String = "") {
        guard !s.isEmpty, r.w > 1, r.h > 1 else { return }
        note(r, "text \"\(s.prefix(24))\"")
        let a = attributed(s, size, weight, color ?? theme.text, align, lines, digits, round)
        // What was searched for, in the accent colour.
        if !mark.isEmpty {
            let found = a.mutableString.range(of: mark, options: [.caseInsensitive, .diacriticInsensitive])
            if found.location != NSNotFound { a.addAttribute(.foregroundColor, value: accent.ns, range: found) }
        }
        let lh = Painter.lineHeight(size, weight, round: round)
        var h = lh
        // One line is always as high as a line: measuring it would be for nothing.
        if lines > 1 {
            let most = min(max(lh, r.h), (lh + 1) * Double(lines))
            let b = a.boundingRect(with: CGSize(width: r.w, height: most + 1),
                                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            h = min(most, max(lh, Double(ceil(b.height))))
        }
        let y = top ? r.y : r.y + (r.h - h) / 2
        withGraphics {
            a.draw(with: CGRect(x: r.x, y: whole(y, glided.y), width: r.w, height: h),
                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
    }

    /// How far the list being drawn is scrolled. Texts and symbols stand on whole points: without this, each of
    /// them would change to the next one at its own moment, and still jump when the list has all but stopped.
    private var glided = (x: 0.0, y: 0.0)

    /// The pixels in a point.
    private var pixels: Double { max(1, Double(hypot(ctx.ctm.a, ctx.ctm.b))) }

    /// The whole point (or `parts` of one) nearest to `v`, chosen as if the list were not scrolled.
    private func whole(_ v: Double, _ glided: Double, _ parts: Double = 1) -> Double {
        ((v + glided) * parts).rounded() / parts - glided
    }

    private func withGraphics(_ body: () -> Void) {
        let old = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        body()
        NSGraphicsContext.current = old
    }

    // MARK: Pictures

    private static var symbols: [String: NSImage] = [:]
    /// Symbols in their colour and size, as pictures (`symbol`).
    private static var tinted: [String: CGImage] = [:]

    /// The first of `names` this macOS has, at `size` points.
    public static func symbolImage(_ names: [String], size: Double, weight: NSFont.Weight = .regular) -> NSImage? {
        let key = "\(names.joined(separator: ","))|\(size)|\(weight.rawValue)"
        if let cached = symbols[key] { return cached }
        let cfg = NSImage.SymbolConfiguration(pointSize: CGFloat(size), weight: weight)
        for name in names {
            if let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
                symbols[key] = img
                return img
            }
        }
        return nil
    }

    /// An SF Symbol in one colour, in the middle of `r`.
    public func symbol(_ names: [String], in r: Rect, size: Double? = nil, color: RGBA? = nil,
                       weight: NSFont.Weight = .regular) {
        let pt = size ?? min(r.w, r.h) * 0.62
        guard let img = Painter.symbolImage(names, size: pt, weight: weight) else {
            circle(r.midX, r.midY, min(r.w, r.h) / 6, color ?? theme.text)
            return
        }
        var s = img.size
        let fit = min(1, r.w / max(1, Double(s.width)), r.h / max(1, Double(s.height)))
        s = CGSize(width: Double(s.width) * fit, height: Double(s.height) * fit)
        let target = CGRect(x: whole(r.midX - Double(s.width) / 2, glided.x), y: whole(r.midY - Double(s.height) / 2, glided.y),
                            width: s.width, height: s.height)
        // In its colour the symbol is drawn once, into a picture: the tab row alone shows fifteen at every draw.
        let tint = color ?? theme.text, scale = Double(abs(ctx.ctm.a))
        let key = "\(names.joined(separator: ","))|\(pt)|\(weight.rawValue)|\(tint.r),\(tint.g),\(tint.b),\(tint.a)|\(scale)|\(s.width)x\(s.height)"
        var made = Painter.tinted[key]
        if made == nil {
            made = Painter.picture(width: Double(s.width), height: Double(s.height), scale: scale, theme: theme) { p in
                let whole = CGRect(x: 0, y: 0, width: s.width, height: s.height)
                p.withGraphics { img.draw(in: whole, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil) }
                p.ctx.setBlendMode(.sourceIn)
                p.ctx.setFillColor(tint.cg)
                p.ctx.fill(whole)
            }.image
            if Painter.tinted.count >= 400 { Painter.tinted.removeAll() }
            Painter.tinted[key] = made
        }
        guard let picture = made else { return }
        ctx.saveGState()
        // (A picture has its first row at the top; this context counts downwards.)
        ctx.translateBy(x: target.minX, y: target.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(picture, in: CGRect(x: 0, y: 0, width: target.width, height: target.height))
        ctx.restoreGState()
    }

    public func symbol(_ name: String, in r: Rect, size: Double? = nil, color: RGBA? = nil, weight: NSFont.Weight = .regular) {
        symbol([name], in: r, size: size, color: color, weight: weight)
    }

    /// A picture filling `r` (cut to fit) or, with `fit`, shown whole inside it.
    public func image(_ img: NSImage, in r: Rect, radius: Double = 0, fit: Bool = false) {
        guard !r.isEmpty, img.size.width > 0, img.size.height > 0 else { return }
        // Whole pixels, so that what was made ready once is only copied, also while a list glides.
        let px = pixels
        let w = (r.w * px).rounded(), h = (r.h * px).rounded()
        guard w >= 1, h >= 1, let ready = ReadyImage.of(img, w: Int(w), h: Int(h), fit: fit) else { return }
        let target = CGRect(x: whole(r.x, glided.x, px), y: whole(r.y, glided.y, px), width: w / px, height: h / px)
        ctx.saveGState()
        if radius > 0 {
            ctx.addPath(path(r, radius))
            ctx.clip()
        }
        ctx.translateBy(x: target.minX, y: target.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(ready, in: CGRect(origin: .zero, size: target.size))
        ctx.restoreGState()
    }

    /// A picture filling `r` that fades away towards its right end, from `from` of the way on; `strength`: how much of it shows.
    public func fading(_ img: NSImage, in r: Rect, from: Double, strength: Double = 1) {
        guard !r.isEmpty, let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [
            CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray, locations: [0, 1]) else { return }
        ctx.saveGState()
        ctx.clip(to: r.cg)
        ctx.setAlpha(CGFloat(strength))
        ctx.beginTransparencyLayer(in: r.cg, auxiliaryInfo: nil)
        image(img, in: r)
        ctx.setBlendMode(.destinationIn)
        ctx.drawLinearGradient(gradient, start: CGPoint(x: r.x + r.w * from, y: 0), end: CGPoint(x: r.maxX, y: 0),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    // MARK: Clicks

    /// Says that a click in `r` means `action`, and lights `r` up while the
    /// pointer is on it. Call it before drawing what is in `r`.
    public func hit(_ r: Rect, _ action: Action, hover: Bool = true, radius: Double = 8, draggable: Bool = false) {
        hits.add(HitRegion(rect: r, action: action, hover: hover, radius: radius, draggable: draggable))
        guard hover else { return }
        if pressed == action { fill(r, veil(0.16), radius: radius) } else if hovered == action { fill(r, veil(0.09), radius: radius) }
    }

    // MARK: Controls

    public func card(_ r: Rect, radius: Double = 12) {
        fill(r, veil(0.06), radius: radius)
    }

    public func button(_ title: String, in r: Rect, _ action: Action, style: ButtonStyle = .soft, symbol name: String? = nil,
                       size: Double = 12, enabled: Bool = true) {
        let radius = r.h / 2
        switch style {
        case .plain: break
        case .soft: fill(r, veil(enabled ? 0.10 : 0.05), radius: radius)
        case .accent: fill(r, enabled ? accent : accent.alpha(0.35), radius: radius)
        }
        if enabled { hit(r, action, radius: radius) }
        let ink = style == .accent ? onAccent : (enabled ? text : subtext)
        var label = r.inset(dx: 8, dy: 0)
        if let name = name {
            let tw = measure(title, size: size, weight: .medium).w
            let iconW = size + 4
            let total = min(label.w, iconW + (title.isEmpty ? 0 : 4 + tw))
            let start = label.x + (label.w - total) / 2
            symbol(name, in: Rect(x: start, y: r.y, w: iconW, h: r.h), size: size, color: ink, weight: .medium)
            label = Rect(x: start + iconW + 4, y: r.y, w: max(0, total - iconW - 4), h: r.h)
            text(title, in: label, size: size, weight: .medium, color: ink)
        } else {
            text(title, in: label, size: size, weight: .medium, color: ink, align: .centre)
        }
    }

    /// A round button with only a picture; `active` fills it with the accent.
    /// `says`: its name, for a sign that doesn't explain itself (not for an ×, a + or an arrow).
    public func iconButton(_ names: [String], in r: Rect, _ action: Action, active: Bool = false, size: Double? = nil,
                           color: RGBA? = nil, enabled: Bool = true, says name: String = "") {
        if enabled, !name.isEmpty { says(name, action, r) }
        let radius = min(r.w, r.h) / 2
        if active { fill(r, accent, radius: radius) }
        if enabled { hit(r, action, radius: radius) }
        let ink = active ? onAccent : (color ?? (enabled ? text : subtext.alpha(0.5)))
        symbol(names, in: r, size: size ?? min(r.w, r.h) * 0.5, color: ink, weight: .medium)
    }

    public func iconButton(_ name: String, in r: Rect, _ action: Action, active: Bool = false, size: Double? = nil,
                           color: RGBA? = nil, enabled: Bool = true, says: String = "") {
        iconButton([name], in: r, action, active: active, size: size, color: color, enabled: enabled, says: says)
    }

    /// What `action` at `r` is called, shown when the pointer stays on it. The island draws it, over everything.
    public func says(_ name: String, _ action: Action, _ r: Rect) {
        if hovered == action { saying = (name, r) }
    }

    /// A small pill to choose one of several; gives back its width.
    @discardableResult
    public func chip(_ title: String, x: Double, y: Double, h: Double = 24, _ action: Action, selected: Bool) -> Double {
        let w = measure(title, size: 11.5, weight: .medium).w + 20
        let r = Rect(x: x, y: y, w: w, h: h)
        fill(r, selected ? accent : veil(0.08), radius: h / 2)
        hit(r, action, radius: h / 2)
        text(title, in: r, size: 11.5, weight: .medium, color: selected ? onAccent : text, align: .centre)
        return w
    }

    /// A switch, 36 by 20, at the right end of `r`.
    public func toggle(in r: Rect, on: Bool, _ action: Action) {
        let track = Rect(x: r.maxX - 36, y: r.midY - 10, w: 36, h: 20)
        fill(track, on ? accent : veil(0.18), radius: 10)
        circle(on ? track.maxX - 10 : track.x + 10, track.midY, 8, .white)
        hit(r, action, hover: false)
    }

    public func progress(in r: Rect, value: Double, color: RGBA? = nil) {
        fill(r, veil(0.14), radius: r.h / 2)
        let v = clamp(value, 0, 1)
        if v > 0 { fill(Rect(x: r.x, y: r.y, w: max(r.h, r.w * v), h: r.h), color ?? accent, radius: r.h / 2) }
    }

    /// A bar to drag. `r` is where it can be pressed; the bar is thinner.
    public func slider(in r: Rect, value: Double, _ action: Action, color: RGBA? = nil, knob: Bool = true) {
        hit(r, action, hover: false)
        let v = clamp(value, 0, 1)
        let bar = Rect(x: r.x, y: r.midY - 3, w: r.w, h: 6)
        progress(in: bar, value: v, color: color)
        if knob { circle(r.x + max(4, min(r.w - 4, r.w * v)), r.midY, 7, .white) }
    }

    /// The one large thing a tab says, at the top of `r`: as large as it fits up to `size`, in the end on two lines. Gives back how high it is.
    @discardableResult
    public func headline(_ s: String, in r: Rect, size: Double = 30, color: RGBA? = nil, align: TextAlign = .left) -> Double {
        let (z, lines, h) = headlineFit(s, r.w, size)
        text(s, in: Rect(x: r.x, y: r.y, w: r.w, h: h), size: z, weight: .heavy, color: color, align: align, lines: lines, top: true, round: true)
        return h
    }

    private func headlineFit(_ s: String, _ w: Double, _ size: Double) -> (size: Double, lines: Int, h: Double) {
        let fit = [size, size * 0.85, size * 0.72].first { measure(s, size: $0, weight: .heavy, round: true).w <= w }
        let z = fit ?? min(19, size * 0.72), lines = measure(s, size: z, weight: .heavy, round: true).w <= w ? 1 : 2
        return (z, lines, Painter.lineHeight(z, .heavy, round: true) * Double(lines) + 1)
    }

    /// A number to be read from afar, its top at the top of `r`. Gives back how high its digits are.
    public func figure(_ s: String, in r: Rect, size: Double, color: RGBA? = nil, digits: Bool = false) -> Double {
        let z = [size, size * 0.76, size * 0.6].first { measure(s, size: $0, weight: .heavy, digits: digits, round: true).w <= r.w } ?? size * 0.45
        let f = Painter.font(z, .heavy, digits: digits, round: true), tall = Double(f.capHeight)
        note(Rect(x: r.x, y: r.y, w: r.w, h: tall), "number")
        // (The font keeps room above and below its digits: here they stand alone.)
        let a = attributed(s, z, .heavy, color ?? theme.text, .left, 1, digits, true)
        withGraphics {
            a.draw(with: CGRect(x: r.x, y: r.y - (Double(f.ascender) - tall), width: r.w, height: Painter.lineHeight(z, .heavy, round: true)),
                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
        return tall
    }

    /// What a tab says when it has nothing to show: one large line, a smaller one, and what can be done about it.
    public func quiet(_ title: String, _ words: String, _ buttons: [(title: String, action: Action)] = [], style: ButtonStyle = .soft, in r: Rect) {
        let sub = words.isEmpty ? 0 : measure(words, size: 13.5, width: min(400, r.w), lines: 3).h
        let head = title.isEmpty ? 0 : headlineFit(title, r.w, 30).h, block = head + 4 + sub + (buttons.isEmpty ? 0 : 14 + 28)
        var y = r.y + max(0, (r.h - block) / 2)
        if !title.isEmpty { headline(title, in: Rect(x: r.x, y: y, w: r.w, h: head), align: .centre) }
        y += head + 4
        text(words, in: Rect(x: r.midX - min(400, r.w) / 2, y: y, w: min(400, r.w), h: sub), size: 13.5, color: subtext, align: .centre, lines: 3, top: true)
        y += sub + 14
        let widths = buttons.map { measure($0.title, size: 12.5, weight: .medium).w + 28 }
        var x = r.midX - (widths.reduce(0, +) + 8 * Double(buttons.count - 1)) / 2
        for (b, w) in zip(buttons, widths) {
            button(b.title, in: Rect(x: x, y: y, w: w, h: 28), b.action, style: style, size: 12.5)
            x += w + 8
        }
    }

    /// What a tab shows when it has nothing: a picture, a line, and a smaller one.
    public func empty(_ symbolName: String, _ title: String, _ subtitle: String = "", in r: Rect) {
        let sub = subtitle.isEmpty ? 0.0 : measure(subtitle, size: 11.5, width: r.w - 40, lines: 2).h + 4
        let total = 34 + 8 + 18 + sub
        var y = r.y + max(0, (r.h - total) / 2)
        symbol(symbolName, in: Rect(x: r.x, y: y, w: r.w, h: 34), size: 26, color: subtext)
        y += 42
        text(title, in: Rect(x: r.x + 20, y: y, w: r.w - 40, h: 18), size: 13, weight: .medium, align: .centre)
        if !subtitle.isEmpty {
            text(subtitle, in: Rect(x: r.x + 20, y: y + 22, w: r.w - 40, h: sub), size: 11.5, color: subtext,
                 align: .centre, lines: 2)
        }
    }

    /// A list that scrolls. `body` draws all of it, moved up by the offset it
    /// is given (to the left when it goes `across`; `contentHeight` is then how wide it is);
    /// what is outside `r` is cut off, clicks too.
    public func scroll(in r: Rect, contentHeight: Double, across: Bool = false, _ scroll: inout Scroll, _ body: (Double) -> Void) {
        let view = across ? r.w : r.h
        scroll.fit(content: contentHeight, view: view)
        if !live { scroll.settle() }
        if dt > 0 { scroll.step(dt) }
        if scroll.moving { requestFrame() }
        let offset = (scroll.offset * pixels).rounded() / pixels
        hits.add(HitRegion(rect: r, action: Action("scroll"), hover: false))
        let checks = bounds
        bounds = nil
        let outer = glided
        if across { glided.x += offset } else { glided.y += offset }
        clip(r) { body(offset) }
        glided = outer
        bounds = checks
        guard scroll.limit > 0 else { return }
        // A thin bar at the right (below) says where in the list this is.
        let bar = max(18, view * view / contentHeight), at = (view - bar) * (offset / scroll.limit)
        fill(across ? Rect(x: r.x + at, y: r.maxY - 3, w: bar, h: 3) : Rect(x: r.maxX - 3, y: r.y + at, w: 3, h: bar), veil(0.22), radius: 1.5)
    }

    /// A place to type. Live, the view puts a real text field there (with the
    /// keyboard, selection and undo macOS gives it); in a picture, the text.
    public func field(_ id: String, in r: Rect, text value: String, placeholder: String = "", multiline: Bool = false,
                      size: Double = 13, style: FieldStyle = .plain) {
        note(r, "field \(id)")
        fields.append(FieldRequest(id: id, rect: r, text: value, placeholder: placeholder, multiline: multiline,
                                   size: size, focus: false, style: style))
        guard !live else { return }
        if value.isEmpty {
            text(placeholder, in: r, size: size, weight: style == .large ? .medium : .regular, color: subtext, lines: multiline ? 20 : 1, top: multiline)
        } else if style == .titled {
            let parts = value.drop { $0.isWhitespace }.split(maxSplits: 1, omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
            let title = parts.first ?? "", h = min(r.h, measure(title, size: FieldStyle.titleSize, weight: .heavy, width: r.w, lines: 3, round: true).h)
            text(title, in: r.cutTop(h).0, size: FieldStyle.titleSize, weight: .heavy, lines: 3, top: true, round: true)
            if parts.count > 1 { text(parts[1], in: r.cutTop(h).1, size: size, lines: 20, top: true) }
        } else {
            text(value, in: r, size: size, weight: style == .large ? .heavy : .regular, lines: multiline ? 20 : 1, top: multiline, round: style == .large)
        }
    }

    /// The outline of a place to drop files on.
    public func dashed(_ r: Rect, radius: Double, _ color: RGBA) {
        ctx.saveGState()
        ctx.addPath(path(r.inset(1), radius))
        ctx.setStrokeColor(color.cg)
        ctx.setLineWidth(1.5)
        ctx.setLineDash(phase: 0, lengths: [6, 5])
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: Checks for the drawing tests

    private func note(_ r: Rect, _ what: String) {
        guard let b = bounds, !b.holds(r, slack: 1) else { return }
        overflow.append("\(what) at \(Int(r.x)),\(Int(r.y)) \(Int(r.w))×\(Int(r.h)) leaves \(Int(b.w))×\(Int(b.h))")
    }

    // MARK: Pictures without a window

    /// Draws into a picture of `width` by `height` points at `scale`. `live`: as for the window, text fields are left to it.
    public static func picture(width: Double, height: Double, scale: Double = 2, theme: Theme, live: Bool = false,
                               _ draw: (Painter) -> Void) -> (image: CGImage?, painter: Painter?) {
        let pw = Int((width * scale).rounded()), ph = Int((height * scale).rounded())
        guard pw > 0, ph > 0, let ctx = CGContext(
            data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return (nil, nil) }
        ctx.translateBy(x: 0, y: CGFloat(ph))
        ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        let p = Painter(ctx: ctx, theme: theme, live: live)
        draw(p)
        return (ctx.makeImage(), p)
    }

    /// A picture as PNG data.
    public static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest) ? data as Data : nil
    }
}
