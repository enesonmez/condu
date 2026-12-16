// Draws Condu's icon and writes Resources/AppIcon.icns. Run from the
// repository: `swift scripts/make-icon.swift`. Only needed when the icon changes.
import AppKit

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
    let colours = [CGColor(srgbRed: 0.05, green: 0.09, blue: 0.16, alpha: 1), CGColor(srgbRed: 0.06, green: 0.24, blue: 0.33, alpha: 1),
                   CGColor(srgbRed: 0.10, green: 0.52, blue: 0.58, alpha: 1)] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colours, locations: [0, 0.6, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: tile.midX, y: tile.maxY), end: CGPoint(x: tile.midX, y: tile.minY), options: [])
    // A soft light under the island, as if it glowed.
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                          colors: [CGColor(srgbRed: 0.17, green: 0.89, blue: 0.92, alpha: 0.55),
                                   CGColor(srgbRed: 0.17, green: 0.89, blue: 0.92, alpha: 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: tile.midX, y: tile.maxY - tile.height * 0.30), startRadius: 0,
                           endCenter: CGPoint(x: tile.midX, y: tile.maxY - tile.height * 0.30), endRadius: tile.width * 0.55, options: [])
    // The island: a black pill hanging from the top edge, shoulders and all.
    let w = tile.width * 0.62, h = tile.height * 0.25, sh = tile.width * 0.05, r = h * 0.48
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
    // What it shows: a dot at the left, three bars of an equaliser at the right.
    let cy = bottom + h * 0.46
    ctx.setFillColor(CGColor(srgbRed: 0.17, green: 0.89, blue: 0.92, alpha: 1))
    let d = h * 0.30
    ctx.fillEllipse(in: CGRect(x: x0 + w * 0.13, y: cy - d / 2, width: d, height: d))
    let bw = w * 0.045
    for (i, f) in [0.36, 0.62, 0.44].enumerated() {
        let bh = h * CGFloat(f)
        let bar = CGRect(x: x1 - w * 0.27 + CGFloat(i) * bw * 1.9, y: cy - bh / 2, width: bw, height: bh)
        ctx.addPath(CGPath(roundedRect: bar, cornerWidth: bw / 2, cornerHeight: bw / 2, transform: nil))
        ctx.fillPath()
    }
    // A card below: the island, opened.
    let card = CGRect(x: tile.midX - tile.width * 0.36, y: tile.minY + tile.height * 0.13, width: tile.width * 0.72, height: tile.height * 0.40)
    ctx.addPath(CGPath(roundedRect: card, cornerWidth: card.height * 0.2, cornerHeight: card.height * 0.2, transform: nil))
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.10))
    ctx.fillPath()
    for (i, f) in [0.78, 0.55, 0.66].enumerated() {
        let line = CGRect(x: card.minX + card.width * 0.10, y: card.maxY - card.height * (0.30 + 0.24 * CGFloat(i)),
                          width: card.width * CGFloat(f) * 0.8, height: card.height * 0.085)
        ctx.addPath(CGPath(roundedRect: line, cornerWidth: line.height / 2, cornerHeight: line.height / 2, transform: nil))
        ctx.setFillColor(CGColor(gray: 1, alpha: i == 0 ? 0.55 : 0.25))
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
