// Draws the small SVG pictures that come with Condu (the assistants' logos).
// macOS 11 has no SVG reader of its own, and these files use little of SVG:
// paths, circles and rectangles, filled with a colour or a gradient. That is
// all this reads; anything else in a file is skipped.

import AppKit
import ConduCore

public final class SVGIcon {
    enum Fill {
        /// No colour of its own: drawn in the text colour.
        case ink
        case colour(RGBA)
        case gradient(String)
    }

    struct Shape {
        var path: CGPath
        var fill: Fill
        var evenOdd: Bool
        var opacity: Double
    }

    struct Gradient {
        var radial = false
        var x1 = 0.0, y1 = 0.0, x2 = 1.0, y2 = 0.0
        var cx = 0.5, cy = 0.5, r = 0.5
        var transform = CGAffineTransform.identity
        var stops: [(offset: Double, colour: RGBA)] = []
    }

    private(set) var box = CGRect(x: 0, y: 0, width: 24, height: 24)
    private(set) var shapes: [Shape] = []
    private(set) var gradients: [String: Gradient] = [:]

    /// Whether every shape takes the text colour (a one-colour logo).
    public var isMono: Bool {
        shapes.allSatisfy { if case .ink = $0.fill { return true } else { return false } }
    }

    public init?(svg: String) {
        guard svg.contains("<svg") else { return nil }
        parse(svg)
        if shapes.isEmpty { return nil }
    }

    private static var cache: [String: SVGIcon?] = [:]

    /// The picture `name`.svg of the app's `brands` folder.
    public static func brand(_ name: String) -> SVGIcon? {
        if let have = cache[name] { return have }
        var icon: SVGIcon?
        if let url = AppResources.url("brands/\(name).svg"), let text = try? String(contentsOf: url, encoding: .utf8) {
            icon = SVGIcon(svg: text)
        }
        cache[name] = icon
        return icon
    }

    // MARK: Reading

    private static let tag = try? NSRegularExpression(pattern: "<(/?)([a-zA-Z]+)\\b([^>]*)>")
    private static let attribute = try? NSRegularExpression(pattern: "([a-zA-Z][a-zA-Z0-9:-]*)\\s*=\\s*\"([^\"]*)\"")

    private func attributes(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        let ns = text as NSString
        for m in SVGIcon.attribute?.matches(in: text, range: NSRange(location: 0, length: ns.length)) ?? [] {
            out[ns.substring(with: m.range(at: 1))] = ns.substring(with: m.range(at: 2))
        }
        return out
    }

    private func parse(_ svg: String) {
        let ns = svg as NSString
        var open: String?
        for m in SVGIcon.tag?.matches(in: svg, range: NSRange(location: 0, length: ns.length)) ?? [] {
            let closing = ns.substring(with: m.range(at: 1)) == "/"
            let name = ns.substring(with: m.range(at: 2))
            let a = attributes(ns.substring(with: m.range(at: 3)))
            if closing {
                if name == "linearGradient" || name == "radialGradient" { open = nil }
                continue
            }
            switch name {
            case "svg":
                let v = SVGIcon.numbers(a["viewBox"] ?? "")
                if v.count == 4, v[2] > 0, v[3] > 0 { box = CGRect(x: v[0], y: v[1], width: v[2], height: v[3]) }
            case "linearGradient", "radialGradient":
                guard let id = a["id"] else { continue }
                var g = Gradient()
                g.radial = name == "radialGradient"
                func n(_ key: String, _ fallback: Double) -> Double { SVGIcon.length(a[key]) ?? fallback }
                (g.x1, g.y1, g.x2, g.y2) = (n("x1", 0), n("y1", 0), n("x2", 1), n("y2", 0))
                (g.cx, g.cy, g.r) = (n("cx", 0.5), n("cy", 0.5), n("r", 0.5))
                if let t = a["gradientTransform"] { g.transform = SVGIcon.transform(t) }
                gradients[id] = g
                open = id
            case "stop":
                guard let id = open else { continue }
                var colour = SVGIcon.colour(a["stop-color"] ?? "#000") ?? RGBA(0, 0, 0)
                if let o = a["stop-opacity"].flatMap(Double.init) { colour = colour.alpha(o) }
                gradients[id]?.stops.append((SVGIcon.length(a["offset"]) ?? 0, colour))
            case "path":
                guard let d = a["d"], let path = SVGPath.parse(d) else { continue }
                add(path, a)
            case "circle":
                let cx = SVGIcon.length(a["cx"]) ?? 0, cy = SVGIcon.length(a["cy"]) ?? 0, r = SVGIcon.length(a["r"]) ?? 0
                guard r > 0 else { continue }
                add(CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil), a)
            case "rect":
                let w = SVGIcon.length(a["width"]) ?? 0, h = SVGIcon.length(a["height"]) ?? 0
                guard w > 0, h > 0 else { continue }
                let r = min(SVGIcon.length(a["rx"]) ?? 0, w / 2, h / 2)
                let rect = CGRect(x: SVGIcon.length(a["x"]) ?? 0, y: SVGIcon.length(a["y"]) ?? 0, width: w, height: h)
                add(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil), a)
            default: break
            }
        }
    }

    private func add(_ path: CGPath, _ a: [String: String]) {
        let fill: Fill
        switch a["fill"] {
        case nil, "currentColor"?: fill = .ink
        case "none"?: return
        case let f? where f.hasPrefix("url(#"): fill = .gradient(String(f.dropFirst(5).dropLast()))
        case let f?: fill = SVGIcon.colour(f).map(Fill.colour) ?? .ink
        }
        shapes.append(Shape(path: path, fill: fill, evenOdd: a["fill-rule"] == "evenodd",
                            opacity: a["fill-opacity"].flatMap(Double.init) ?? 1))
    }

    /// "#fff" as well as "#ffffff".
    static func colour(_ s: String) -> RGBA? {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.count == 4, t.hasPrefix("#") { return RGBA(hex: "#" + t.dropFirst().map { "\($0)\($0)" }.joined()) }
        return RGBA(hex: t)
    }

    static func numbers(_ s: String) -> [Double] {
        s.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
    }

    /// "12", "12.5", "40%".
    static func length(_ s: String?) -> Double? {
        guard let s = s?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        if s.hasSuffix("%") { return Double(s.dropLast()).map { $0 / 100 } }
        return Double(s)
    }

    /// "translate(…) rotate(…) scale(…) matrix(…)", applied as SVG does: the last one first.
    static func transform(_ s: String) -> CGAffineTransform {
        var t = CGAffineTransform.identity
        guard let re = try? NSRegularExpression(pattern: "([a-zA-Z]+)\\s*\\(([^)]*)\\)") else { return t }
        let ns = s as NSString
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            let v = numbers(ns.substring(with: m.range(at: 2)))
            let one: CGAffineTransform
            switch ns.substring(with: m.range(at: 1)) {
            case "matrix" where v.count == 6:
                one = CGAffineTransform(a: CGFloat(v[0]), b: CGFloat(v[1]), c: CGFloat(v[2]), d: CGFloat(v[3]), tx: CGFloat(v[4]), ty: CGFloat(v[5]))
            case "translate" where !v.isEmpty: one = CGAffineTransform(translationX: CGFloat(v[0]), y: CGFloat(v.count > 1 ? v[1] : 0))
            case "scale" where !v.isEmpty: one = CGAffineTransform(scaleX: CGFloat(v[0]), y: CGFloat(v.count > 1 ? v[1] : v[0]))
            case "rotate" where !v.isEmpty:
                let r = CGAffineTransform(rotationAngle: CGFloat(v[0] * .pi / 180))
                if v.count == 3 {
                    one = CGAffineTransform(translationX: CGFloat(-v[1]), y: CGFloat(-v[2])).concatenating(r)
                        .concatenating(CGAffineTransform(translationX: CGFloat(v[1]), y: CGFloat(v[2])))
                } else {
                    one = r
                }
            default: continue
            }
            t = one.concatenating(t)
        }
        return t
    }

    // MARK: Drawing

    /// Draws the picture whole inside `r`, in a context whose y grows downwards.
    public func draw(_ ctx: CGContext, in r: Rect, ink: RGBA) {
        let scale = min(r.w / Double(box.width), r.h / Double(box.height))
        guard scale > 0 else { return }
        ctx.saveGState()
        ctx.translateBy(x: CGFloat(r.x + (r.w - Double(box.width) * scale) / 2), y: CGFloat(r.y + (r.h - Double(box.height) * scale) / 2))
        ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        ctx.translateBy(x: -box.minX, y: -box.minY)
        for shape in shapes {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(shape.opacity))
            ctx.addPath(shape.path)
            switch shape.fill {
            case .ink:
                ctx.setFillColor(ink.cg)
                ctx.fillPath(using: shape.evenOdd ? .evenOdd : .winding)
            case .colour(let c):
                ctx.setFillColor(c.cg)
                ctx.fillPath(using: shape.evenOdd ? .evenOdd : .winding)
            case .gradient(let id):
                guard let g = gradients[id], g.stops.count > 1,
                      let cg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: g.stops.map { $0.colour.cg } as CFArray,
                                          locations: g.stops.map { CGFloat($0.offset) }) else {
                    ctx.setFillColor((gradients[id]?.stops.first?.colour ?? ink).cg)
                    ctx.fillPath(using: shape.evenOdd ? .evenOdd : .winding)
                    break
                }
                ctx.clip(using: shape.evenOdd ? .evenOdd : .winding)
                ctx.concatenate(g.transform)
                let both: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                if g.radial {
                    let c = CGPoint(x: g.cx, y: g.cy)
                    ctx.drawRadialGradient(cg, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(g.r), options: both)
                } else {
                    ctx.drawLinearGradient(cg, start: CGPoint(x: g.x1, y: g.y1), end: CGPoint(x: g.x2, y: g.y2), options: both)
                }
            }
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }
}

/// The `d` of an SVG path as a CGPath.
enum SVGPath {
    static func parse(_ d: String) -> CGPath? {
        var s = Scanner(Array(d.utf8))
        let path = CGMutablePath()
        var cur = CGPoint.zero, start = CGPoint.zero
        var lastControl: CGPoint?
        var lastCommand: UInt8 = 0
        var command: UInt8 = 0
        var drew = false

        while true {
            s.skip()
            guard let c = s.peek() else { break }
            if (c >= 65 && c <= 90) || (c >= 97 && c <= 122) {
                command = c
                s.at += 1
            } else if command == 0 {
                return nil
            } else if command == 77 {   // more pairs after "M" are lines
                command = 76
            } else if command == 109 {
                command = 108
            }
            let rel = command >= 97
            func point(_ x: Double, _ y: Double) -> CGPoint {
                rel ? CGPoint(x: cur.x + CGFloat(x), y: cur.y + CGFloat(y)) : CGPoint(x: x, y: y)
            }
            let upper = rel ? command - 32 : command
            switch upper {
            case 77:   // M
                guard let x = s.number(), let y = s.number() else { return nil }
                cur = point(x, y)
                start = cur
                path.move(to: cur)
                lastControl = nil
            case 76:   // L
                guard let x = s.number(), let y = s.number() else { return nil }
                cur = point(x, y)
                path.addLine(to: cur)
                lastControl = nil
            case 72:   // H
                guard let x = s.number() else { return nil }
                cur = CGPoint(x: rel ? cur.x + CGFloat(x) : CGFloat(x), y: cur.y)
                path.addLine(to: cur)
                lastControl = nil
            case 86:   // V
                guard let y = s.number() else { return nil }
                cur = CGPoint(x: cur.x, y: rel ? cur.y + CGFloat(y) : CGFloat(y))
                path.addLine(to: cur)
                lastControl = nil
            case 67:   // C
                guard let x1 = s.number(), let y1 = s.number(), let x2 = s.number(), let y2 = s.number(), let x = s.number(),
                      let y = s.number() else { return nil }
                let c1 = point(x1, y1), c2 = point(x2, y2), end = point(x, y)
                path.addCurve(to: end, control1: c1, control2: c2)
                lastControl = c2
                cur = end
            case 83:   // S
                guard let x2 = s.number(), let y2 = s.number(), let x = s.number(), let y = s.number() else { return nil }
                let smooth = lastCommand == 67 || lastCommand == 83
                let c1 = smooth ? reflect(lastControl ?? cur, about: cur) : cur
                let c2 = point(x2, y2), end = point(x, y)
                path.addCurve(to: end, control1: c1, control2: c2)
                lastControl = c2
                cur = end
            case 81:   // Q
                guard let x1 = s.number(), let y1 = s.number(), let x = s.number(), let y = s.number() else { return nil }
                let c1 = point(x1, y1), end = point(x, y)
                path.addQuadCurve(to: end, control: c1)
                lastControl = c1
                cur = end
            case 84:   // T
                guard let x = s.number(), let y = s.number() else { return nil }
                let smooth = lastCommand == 81 || lastCommand == 84
                let c1 = smooth ? reflect(lastControl ?? cur, about: cur) : cur
                let end = point(x, y)
                path.addQuadCurve(to: end, control: c1)
                lastControl = c1
                cur = end
            case 65:   // A
                guard let rx = s.number(), let ry = s.number(), let rot = s.number(), let large = s.flag(), let sweep = s.flag(),
                      let x = s.number(), let y = s.number() else { return nil }
                let end = point(x, y)
                arc(path, from: cur, to: end, rx: rx, ry: ry, rotation: rot, large: large, sweep: sweep)
                cur = end
                lastControl = nil
            case 90:   // Z
                path.closeSubpath()
                cur = start
                lastControl = nil
            default:
                return nil
            }
            lastCommand = upper
            drew = true
        }
        return drew ? path : nil
    }

    static func reflect(_ p: CGPoint, about c: CGPoint) -> CGPoint {
        CGPoint(x: 2 * c.x - p.x, y: 2 * c.y - p.y)
    }

    /// An elliptical arc as SVG gives it (two end points), drawn with curves.
    static func arc(_ path: CGMutablePath, from p0: CGPoint, to p1: CGPoint, rx rxIn: Double, ry ryIn: Double, rotation: Double,
                    large: Bool, sweep: Bool) {
        var rx = abs(rxIn), ry = abs(ryIn)
        if rx == 0 || ry == 0 || p0 == p1 {
            path.addLine(to: p1)
            return
        }
        let phi = rotation * .pi / 180
        let cosP = cos(phi), sinP = sin(phi)
        let dx = Double(p0.x - p1.x) / 2, dy = Double(p0.y - p1.y) / 2
        let x1 = cosP * dx + sinP * dy, y1 = -sinP * dx + cosP * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= lambda.squareRoot()
            ry *= lambda.squareRoot()
        }
        let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var k = den == 0 ? 0 : (max(0, num) / den).squareRoot()
        if large == sweep { k = -k }
        let cxp = k * rx * y1 / ry, cyp = -k * ry * x1 / rx
        let cx = cosP * cxp - sinP * cyp + Double(p0.x + p1.x) / 2
        let cy = sinP * cxp + cosP * cyp + Double(p0.y + p1.y) / 2
        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy, len = (ux * ux + uy * uy).squareRoot() * (vx * vx + vy * vy).squareRoot()
            var a = acos(max(-1, min(1, len == 0 ? 1 : dot / len)))
            if ux * vy - uy * vx < 0 { a = -a }
            return a
        }
        let theta = angle(1, 0, (x1 - cxp) / rx, (y1 - cyp) / ry)
        var delta = angle((x1 - cxp) / rx, (y1 - cyp) / ry, (-x1 - cxp) / rx, (-y1 - cyp) / ry)
        if !sweep, delta > 0 { delta -= 2 * .pi } else if sweep, delta < 0 { delta += 2 * .pi }
        let pieces = max(1, Int(ceil(abs(delta) / (.pi / 2))))
        let step = delta / Double(pieces)
        let t = 4.0 / 3.0 * tan(step / 4)
        func at(_ a: Double) -> (CGPoint, Double, Double) {
            let ca = cos(a), sa = sin(a)
            let x = cx + rx * cosP * ca - ry * sinP * sa, y = cy + rx * sinP * ca + ry * cosP * sa
            let ddx = -rx * cosP * sa - ry * sinP * ca, ddy = -rx * sinP * sa + ry * cosP * ca
            return (CGPoint(x: x, y: y), ddx, ddy)
        }
        var a = theta
        for _ in 0..<pieces {
            let (pa, dax, day) = at(a)
            let (pb, dbx, dby) = at(a + step)
            path.addCurve(to: pb, control1: CGPoint(x: Double(pa.x) + t * dax, y: Double(pa.y) + t * day),
                          control2: CGPoint(x: Double(pb.x) - t * dbx, y: Double(pb.y) - t * dby))
            a += step
        }
    }

    struct Scanner {
        var bytes: [UInt8]
        var at = 0

        init(_ bytes: [UInt8]) {
            self.bytes = bytes
        }

        mutating func skip() {
            while at < bytes.count, bytes[at] == 32 || bytes[at] == 44 || bytes[at] == 10 || bytes[at] == 9 || bytes[at] == 13 { at += 1 }
        }

        mutating func peek() -> UInt8? {
            at < bytes.count ? bytes[at] : nil
        }

        /// A number as SVG writes them: "-1.5", ".5", "1e-3", and "0.5.5" is two.
        mutating func number() -> Double? {
            skip()
            let start = at
            if at < bytes.count, bytes[at] == 45 || bytes[at] == 43 { at += 1 }
            var digits = 0
            while at < bytes.count, bytes[at] >= 48, bytes[at] <= 57 { at += 1; digits += 1 }
            if at < bytes.count, bytes[at] == 46 {
                at += 1
                while at < bytes.count, bytes[at] >= 48, bytes[at] <= 57 { at += 1; digits += 1 }
            }
            guard digits > 0 else {
                at = start
                return nil
            }
            if at < bytes.count, bytes[at] == 101 || bytes[at] == 69 {
                var j = at + 1
                if j < bytes.count, bytes[j] == 45 || bytes[j] == 43 { j += 1 }
                let e = j
                while j < bytes.count, bytes[j] >= 48, bytes[j] <= 57 { j += 1 }
                if j > e { at = j }
            }
            return Double(String(decoding: bytes[start..<at], as: UTF8.self))
        }

        /// One of an arc's two flags: a single 0 or 1, often with nothing after it.
        mutating func flag() -> Bool? {
            skip()
            guard at < bytes.count, bytes[at] == 48 || bytes[at] == 49 else { return nil }
            at += 1
            return bytes[at - 1] == 49
        }
    }
}

public extension Painter {
    /// A brand's logo from the app's `brands` folder; false when there is none.
    @discardableResult
    func brand(_ name: String, in r: Rect, ink: RGBA? = nil) -> Bool {
        guard let icon = SVGIcon.brand(name) else { return false }
        icon.draw(ctx, in: r, ink: ink ?? text)
        return true
    }
}
