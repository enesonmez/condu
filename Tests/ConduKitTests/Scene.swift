// What the README's pictures stand on: a landscape drawn here, the photographs some of
// them show (where those come from: THIRD-PARTY-NOTICES.md), and the island on it as glass, the way a Mac shows it.
// Only while CONDU_SHOTS is set; otherwise the tests draw on nothing as before.

import AppKit
import CoreImage
import ConduCore
@testable import ConduKit

extension Draw {
    /// Pictures are being written for the README.
    static var shooting: Bool { !(ProcessInfo.processInfo.environment["CONDU_SHOTS"] ?? "").isEmpty }
    /// The colours the README's pictures show: Condu's own.
    static let readme = Config().resolvedTheme()
    /// While shooting, the photograph `name` (docs/pictures/photos), a JPEG's bytes: in the README real pictures stand
    /// where the tests make do with drawn ones.
    static func photo(_ name: String) -> Data? {
        guard shooting else { return nil }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try? Data(contentsOf: root.appendingPathComponent("docs/pictures/photos/\(name).jpg"))
    }
    /// The landscape shows this far around the island.
    static let around = (side: 70.0, below: 64.0)

    /// The landscape in `w` × `h` points, and the same seen through frosted glass.
    static func scene(w: Double, h: Double) -> (plain: CGImage, frosted: CGImage) {
        let key = "\(w)x\(h)"
        if let s = scenes[key] { return s }
        let plain = landscape(w: w, h: h)
        let ci = CIImage(cgImage: plain)
        let blurred = ci.clampedToExtent().applyingGaussianBlur(sigma: 18 * Double(plain.width) / w).cropped(to: ci.extent)
        let frosted = CIContext().createCGImage(blurred, from: ci.extent) ?? plain
        scenes[key] = (plain, frosted)
        return (plain, frosted)
    }
    private static var scenes: [String: (plain: CGImage, frosted: CGImage)] = [:]

    /// The landscape, then `shape` in it as glass: the landscape blurred, macOS' material, the theme's tint.
    /// `notch`, in the picture's points, is black over all of it: the screen has no pixels there.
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
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        if theme.backdrop == .glass {
            put(s.frosted)
            // What NSVisualEffectView's .hudWindow and .popover lay over the blur.
            ctx.setFillColor((theme.isLight ? RGBA(0xF4, 0xF4, 0xF6, 0x70) : RGBA(0x18, 0x18, 0x1A, 0x48)).cg)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }
        ctx.setFillColor((theme.backdrop == .glass ? theme.tint : theme.tint.alpha(1)).cg)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
        if let n = notch { p.fill(n, RGBA(0, 0, 0), radius: 8) }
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

    /// Folds of silk under an evening sky, the width of `w`, from the top. Painted once, pixel by pixel.
    private static func landscape(w: Double, h: Double) -> CGImage {
        let tall = min(evening.height, Int((Double(evening.width) * h / w).rounded()))
        return evening.cropping(to: CGRect(x: 0, y: 0, width: evening.width, height: tall)) ?? evening
    }

    private static let evening: CGImage = {
        let wide = 1400, tall = 788
        typealias RGB = (Double, Double, Double)
        func c(_ hex: Int) -> RGB { (Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255) }
        func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
            let t = min(1, max(0, t))
            return (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        }
        func ease(_ t: Double) -> Double { let u = min(1, max(0, t)); return u * u * (3 - 2 * u) }
        // Far to near: where it lies, how high it swings, how often, from where; its lit crest and its shade.
        let folds: [(y: Double, swing: Double, waves: Double, from: Double, lit: RGB, shade: RGB)] = [
            (0.50, 0.055, 1.1, 0.2, c(0xE77A86), c(0x9A4A86)), (0.58, 0.070, 1.4, 1.9, c(0xD9688A), c(0x5F3A86)),
            (0.67, 0.075, 1.0, 3.4, c(0x8A5BB8), c(0x2C3A86)), (0.76, 0.070, 1.6, 0.9, c(0x3F86C9), c(0x123F78)),
            (0.86, 0.060, 1.2, 2.6, c(0x2BB3B8), c(0x0A3A55)),
        ]
        let sky = [c(0x10164A), c(0x4B3F9E), c(0xC9689F), c(0xFFB48A)], crest = c(0xFFF1DC)
        var pixels = [UInt8](repeating: 255, count: wide * tall * 4)
        pixels.withUnsafeMutableBufferPointer { all in
            let out = all.baseAddress!
            DispatchQueue.concurrentPerform(iterations: tall) { row in
                let y = Double(row) / Double(tall)
                let above = mix(mix(mix(sky[0], sky[1], ease(y / 0.30)), sky[2], ease((y - 0.16) / 0.30)), sky[3], ease((y - 0.36) / 0.24))
                for col in 0..<wide {
                    let x = Double(col) / Double(wide), dx = (x - 0.72) * Double(wide) / Double(tall), dy = y - 0.47
                    let sun = exp(-(dx * dx + dy * dy) / 0.09) * 0.42
                    var v = (above.0 + sun, above.1 + sun * 0.6, above.2 + sun * 0.36)
                    for f in folds {
                        let turn = 2 * Double.pi * f.waves * x
                        let d = y - f.y - f.swing * (sin(turn + f.from) + 0.45 * sin(2.1 * turn + f.from * 1.7))
                        if d < 0 { let dim = 1 - 0.28 * exp(d / 0.05); v = (v.0 * dim, v.1 * dim, v.2 * dim) }
                        guard d > -0.002 else { continue }
                        let deep = max(0, d), light = 0.75 + 0.25 * sin(turn + f.from + 1.2)
                        let fold = mix(mix(f.lit, f.shade, (1 - exp(-deep / 0.085)) * (1.15 - 0.35 * light)), crest, exp(-deep / 0.006) * 0.35 * light)
                        v = mix(v, fold, d * Double(tall) / 1.6 + 0.5)
                    }
                    let at = (row * wide + col) * 4
                    out[at] = UInt8(min(1, max(0, v.0)) * 255)
                    out[at + 1] = UInt8(min(1, max(0, v.1)) * 255)
                    out[at + 2] = UInt8(min(1, max(0, v.2)) * 255)
                }
            }
        }
        return pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: wide, height: tall, bitsPerComponent: 8, bytesPerRow: wide * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!.makeImage()!
        }
    }()

    /// The closed island as its screen shows it. Shooting, on the landscape and over the notch; otherwise in its colour alone.
    @discardableResult
    static func closed(_ name: String, _ layout: IslandLayout, on screen: ScreenInfo, theme: Theme, fill: RGBA? = nil,
                       _ body: (Painter) -> Void) -> CGImage? {
        let r = layout.rect
        guard shooting else {
            return picture(name, w: r.w, h: r.h, theme: theme) { p in
                p.fill(Rect(x: 0, y: 0, w: r.w, h: r.h), fill ?? theme.tint.alpha(1), radius: layout.hanging ? 0 : layout.radius)
                body(p)
                edge(p, layout)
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
            edge(p, layout)
            // Over everything: what is drawn behind the notch nobody sees.
            if let n = notch { p.fill(n.offset(dx: -m, dy: 0), RGBA(0, 0, 0), radius: 8) }
        }
    }
}
