// Draws Condu's icon and writes Resources/AppIcon.icns. Run from the
// repository: `swift scripts/make-icon.swift`. Only needed when the icon changes.
import AppKit

let lime = CGColor(srgbRed: 0.827, green: 0.949, blue: 0.294, alpha: 1)

func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // The rounded square macOS icons sit in, with the usual margin.
    let m = s * 0.098
    let tile = CGRect(x: m, y: m, width: s - 2 * m, height: s - 2 * m)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: tile.width * 0.225, cornerHeight: tile.width * 0.225, transform: nil)
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()
    let colours = [CGColor(srgbRed: 0.04, green: 0.17, blue: 0.20, alpha: 1), CGColor(srgbRed: 0.06, green: 0.28, blue: 0.32, alpha: 1),
                   CGColor(srgbRed: 0.09, green: 0.42, blue: 0.46, alpha: 1)] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colours, locations: [0, 0.6, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: tile.midX, y: tile.maxY), end: CGPoint(x: tile.midX, y: tile.minY), options: [])
    // A soft light under the island, as if it glowed.
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                          colors: [CGColor(srgbRed: 0.16, green: 0.66, blue: 0.70, alpha: 0.45),
                                   CGColor(srgbRed: 0.16, green: 0.66, blue: 0.70, alpha: 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: tile.midX, y: tile.maxY - tile.height * 0.62), startRadius: 0,
                           endCenter: CGPoint(x: tile.midX, y: tile.maxY - tile.height * 0.62), endRadius: tile.width * 0.55, options: [])
    // The island: a black pill hanging from the top edge, shoulders and all.
    let w = tile.width * 0.74, h = tile.height * 0.56, sh = tile.width * 0.05, r = h * 0.40
    let x0 = tile.midX - w / 2, x1 = tile.midX + w / 2, top = tile.maxY, bottom = tile.maxY - h
    let p = CGMutablePath()
    p.move(to: CGPoint(x: x0 - sh, y: top))
    p.addQuadCurve(to: CGPoint(x: x0, y: top - sh), control: CGPoint(x: x0, y: top))
    p.addLine(to: CGPoint(x: x0, y: bottom + r))
    p.addQuadCurve(to: CGPoint(x: x0 + r, y: bottom), control: CGPoint(x: x0, y: bottom))
    p.addLine(to: CGPoint(x: x1 - r, y: bottom))
    p.addQuadCurve(to: CGPoint(x: x1, y: bottom + r), control: CGPoint(x: x1, y: bottom))
    p.addLine(to: CGPoint(x: x1, y: top - sh))
    p.addQuadCurve(to: CGPoint(x: x1 + sh, y: top), control: CGPoint(x: x1, y: top))
    p.closeSubpath()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.04, color: CGColor(gray: 0, alpha: 0.5))
    ctx.addPath(p)
    ctx.setFillColor(CGColor(gray: 0.02, alpha: 1))
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    // Its edge, which shows how far something has come.
    let rim = CGMutablePath()
    rim.move(to: CGPoint(x: x0, y: bottom + r))
    rim.addQuadCurve(to: CGPoint(x: x0 + r, y: bottom), control: CGPoint(x: x0, y: bottom))
    rim.addLine(to: CGPoint(x: x1 - r, y: bottom))
    rim.addQuadCurve(to: CGPoint(x: x1, y: bottom + r), control: CGPoint(x: x1, y: bottom))
    ctx.setLineWidth(tile.width * 0.052)
    ctx.setLineCap(.round)
    ctx.addPath(rim)
    ctx.setStrokeColor(CGColor(srgbRed: 0.30, green: 0.56, blue: 0.59, alpha: 1))
    ctx.strokePath()
    ctx.addPath(rim.copy(dashingWithPhase: 0, lengths: [w * 0.88, w * 9]))
    ctx.setStrokeColor(lime)
    ctx.strokePath()
    // What it shows: a dot at the left, three bars of an equaliser at the right.
    let cy = bottom + h * 0.54
    ctx.setFillColor(lime)
    let d = h * 0.24
    ctx.fillEllipse(in: CGRect(x: x0 + w * 0.17, y: cy - d / 2, width: d, height: d))
    let bw = w * 0.066
    for (i, f) in [0.36, 0.62, 0.44].enumerated() {
        let bh = h * CGFloat(f)
        let bar = CGRect(x: x1 - w * 0.44 + CGFloat(i) * bw * 1.9, y: cy - bh / 2, width: bw, height: bh)
        ctx.addPath(CGPath(roundedRect: bar, cornerWidth: bw / 2, cornerHeight: bw / 2, transform: nil))
        ctx.fillPath()
    }
    ctx.restoreGState()
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let set = URL(fileURLWithPath: "build/AppIcon.iconset")
try? fm.removeItem(at: set)
try fm.createDirectory(at: set, withIntermediateDirectories: true)
for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                   ("256x256", 256), ("256x256@2x", 512), ("512x512", 512)] {
    try draw(px).write(to: set.appendingPathComponent("icon_\(name).png"))
}
try fm.createDirectory(at: URL(fileURLWithPath: "docs/pictures"), withIntermediateDirectories: true)
try draw(256).write(to: URL(fileURLWithPath: "docs/pictures/logo.png"))
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try tool.run()
tool.waitUntilExit()
print(tool.terminationStatus == 0 ? "wrote Resources/AppIcon.icns" : "iconutil failed")
