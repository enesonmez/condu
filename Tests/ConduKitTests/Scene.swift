// What the README's pictures stand on: a landscape drawn here (no picture of
// anyone's is shipped), and the island on it as glass, the way a Mac shows it.
// Only while CONDU_SHOTS is set; otherwise the tests draw on nothing as before.

import AppKit
import CoreImage
import ConduCore
@testable import ConduKit

extension Draw {
    /// Pictures are being written for the README.
    static var shooting: Bool { !(ProcessInfo.processInfo.environment["CONDU_SHOTS"] ?? "").isEmpty }
    /// The colours the README's pictures show: Forest, half see-through.
    static let readme = Theme.builtins().first { $0.name == "forest" }!.theme.withOpacity(50)
    /// The landscape shows this far around the island.
    static let around = (side: 34.0, below: 40.0)

    /// The landscape in `w` × `h` points, and the same seen through frosted glass.
    static func scene(w: Double, h: Double) -> (plain: CGImage, frosted: CGImage) {
        let key = "\(w)x\(h)"
        if let s = scenes[key] { return s }
        let plain = landscape(w: w, h: h)
        let ci = CIImage(cgImage: plain)
        let blurred = ci.clampedToExtent().applyingGaussianBlur(sigma: 36).cropped(to: ci.extent)
        let frosted = CIContext().createCGImage(blurred, from: ci.extent) ?? plain
        scenes[key] = (plain, frosted)
        return (plain, frosted)
    }
    private static var scenes: [String: (plain: CGImage, frosted: CGImage)] = [:]

    /// The landscape, then `shape` in it as glass: the landscape blurred, macOS' material, the theme's tint.
    /// `notch`, in the picture's points, is drawn black under the glass, as the screen has it.
    static func backdrop(_ p: Painter, w: Double, h: Double, shape: CGPath, theme: Theme, notch: Rect? = nil) {
        let s = scene(w: w, h: h), ctx = p.ctx
        func put(_ image: CGImage) {
            ctx.saveGState()
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            ctx.restoreGState()
        }
        put(s.plain)
        if let n = notch { p.fill(n, RGBA(0, 0, 0), radius: 8) }
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        if theme.backdrop == .glass {
            put(s.frosted)
            if let n = notch { p.fill(n, RGBA(0, 0, 0), radius: 8) }
            // What NSVisualEffectView's .hudWindow and .popover lay over the blur.
            ctx.setFillColor((theme.isLight ? RGBA(0xF4, 0xF4, 0xF6, 0x70) : RGBA(0x18, 0x18, 0x1A, 0x48)).cg)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }
        ctx.setFillColor((theme.backdrop == .glass ? theme.tint : theme.tint.alpha(1)).cg)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
    }

    /// The colours the "Wallpaper" theme takes from the landscape.
    static func sceneTheme() -> Theme {
        let side = WallColours.lookPixels
        var out = [UInt8](repeating: 0, count: side * side * 4)
        out.withUnsafeMutableBytes { raw in
            let ctx = CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            ctx?.draw(landscape(w: 600, h: 400), in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return WallColours.theme(of: out)
    }

    /// Morning over wooded hills: a sky, a low sun, ridges that darken as they come near, and pines in front.
    private static func landscape(w: Double, h: Double) -> CGImage {
        let scale = 2.0
        let ctx = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        // Points from the bottom here (Core Graphics' own way); `y(t)` is a share of the height from the top.
        func y(_ t: Double) -> Double { h * (1 - t) }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        func gradient(_ stops: [(RGBA, CGFloat)]) -> CGGradient {
            CGGradient(colorsSpace: space, colors: stops.map { $0.0.cg } as CFArray, locations: stops.map { $0.1 })!
        }
        ctx.drawLinearGradient(gradient([(RGBA(0x2E, 0x5C, 0x7A), 0), (RGBA(0x6F, 0x9F, 0xB4), 0.55), (RGBA(0xE9, 0xD8, 0xB4), 1)]),
                               start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: y(0.62)), options: [.drawsAfterEndLocation])
        let sun = CGPoint(x: w * 0.74, y: y(0.5))
        ctx.drawRadialGradient(gradient([(RGBA(0xFF, 0xEC, 0xC2, 0xE0), 0), (RGBA(0xFF, 0xD9, 0x9A, 0), 1)]),
                               startCenter: sun, startRadius: 0, endCenter: sun, endRadius: CGFloat(h * 0.45), options: [])

        // The same ridge every time: no randomness in a test picture.
        func ridge(top: Double, swing: Double, waves: [(Double, Double)], colour: RGBA) {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 0))
            var x = 0.0
            while x <= w + 4 {
                let u = x / w
                let lift = waves.reduce(0) { $0 + sin(u * $1.0 * .pi * 2 + $1.1) } / Double(waves.count)
                path.addLine(to: CGPoint(x: x, y: y(top) + lift * swing * h))
                x += 4
            }
            path.addLine(to: CGPoint(x: w, y: 0))
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(colour.cg)
            ctx.fillPath()
        }
        ridge(top: 0.6, swing: 0.06, waves: [(1.3, 0.4), (2.9, 1.7)], colour: RGBA(0x7F, 0xA4, 0x9C))
        ridge(top: 0.68, swing: 0.07, waves: [(1.7, 2.2), (4.1, 0.3)], colour: RGBA(0x4C, 0x7A, 0x63))
        ridge(top: 0.77, swing: 0.05, waves: [(2.3, 1.1), (5.3, 2.9)], colour: RGBA(0x2D, 0x56, 0x3F))

        // Two rows of pines, the near one larger and darker.
        func pines(base: Double, size: Double, step: Double, colour: RGBA, seed: Double) {
            ctx.setFillColor(colour.cg)
            var x = -step / 2
            var i = seed
            while x < w + step {
                i += 1
                let tall = size * (0.75 + 0.35 * abs(sin(i * 1.93)))
                let foot = y(base) + sin(i * 0.71) * size * 0.08
                let half = tall * 0.24
                let tree = CGMutablePath()
                for tier in 0..<3 {
                    let t = Double(tier), bottom = foot + tall * (0.12 + 0.26 * t), width = half * (1 - 0.24 * t)
                    tree.move(to: CGPoint(x: x - width, y: bottom))
                    tree.addLine(to: CGPoint(x: x, y: bottom + tall * 0.42))
                    tree.addLine(to: CGPoint(x: x + width, y: bottom))
                    tree.closeSubpath()
                }
                tree.addRect(CGRect(x: x - half * 0.1, y: foot, width: half * 0.2, height: tall * 0.16))
                ctx.addPath(tree)
                ctx.fillPath()
                x += step * (0.7 + 0.5 * abs(sin(i * 2.71)))
            }
        }
        pines(base: 0.82, size: h * 0.14, step: h * 0.05, colour: RGBA(0x1F, 0x45, 0x30), seed: 3)
        ridge(top: 0.88, swing: 0.025, waves: [(3.1, 0.6), (7.0, 1.9)], colour: RGBA(0x16, 0x36, 0x25))
        pines(base: 0.97, size: h * 0.24, step: h * 0.08, colour: RGBA(0x0D, 0x24, 0x18), seed: 11)
        return ctx.makeImage()!
    }

    /// The closed island as its screen shows it. Shooting, on the landscape and over the notch; otherwise in its colour alone.
    @discardableResult
    static func closed(_ name: String, _ layout: IslandLayout, on screen: ScreenInfo, theme: Theme, fill: RGBA? = nil,
                       _ body: (Painter) -> Void) -> CGImage? {
        let r = layout.rect
        guard shooting else {
            return picture(name, w: r.w, h: r.h, theme: theme) { p in
                p.fill(Rect(x: 0, y: 0, w: r.w, h: r.h), fill ?? theme.tint.alpha(1), radius: layout.hanging ? 0 : layout.radius)
                body(p)
            }
        }
        let theme = readme, m = around.side * 0.7
        let w = r.w + 2 * m, h = r.h + m
        return picture(name, w: w, h: h, theme: theme) { p in
            let shape = IslandShape.path(Rect(x: m, y: 0, w: r.w, h: r.h), radius: layout.radius, shoulder: layout.shoulder,
                                         hanging: layout.hanging)
            let notch = screen.hasNotch ? Rect(x: m + screen.notchX - r.x, y: -8, w: screen.notchWidth, h: screen.notchHeight + 8) : nil
            backdrop(p, w: w, h: h, shape: shape, theme: theme, notch: notch)
            p.ctx.translateBy(x: CGFloat(m), y: 0)
            body(p)
        }
    }
}
