// Draws what lies behind the signs in the window of Condu.dmg: petrol, the closed island at the top, an arrow from Condu to
// Applications, and a plate under each name. As in design/dmg.py, which was agreed on. Run by scripts/make-dmg-window.sh.
// Finder picks the colour of the names, black or white: on the plates both can be read.
import AppKit

let width = 660.0, height = 400.0
let lime = NSColor(srgbRed: 0xD3 / 255, green: 0xF2 / 255, blue: 0x4B / 255, alpha: 1)
func rgb(_ hex: Int) -> NSColor { NSColor(srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1) }

func draw(_ scale: Double, to path: String) throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                               isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!.retagging(with: .sRGB)!
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Counted from the top, as Finder counts.
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.translateBy(x: 0, y: height)
    ctx.scaleBy(x: 1, y: -1)
    NSGradient(starting: rgb(0x0B2227), ending: rgb(0x12434B))!.draw(from: .zero, to: NSPoint(x: 0, y: height), options: [])

    func line(_ points: [(Double, Double)], _ w: Double, _ color: NSColor) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: points[0].0, y: points[0].1))
        points.dropFirst().forEach { p.line(to: NSPoint(x: $0.0, y: $0.1)) }
        (p.lineWidth, p.lineCapStyle, p.lineJoinStyle) = (w, .round, .round)
        color.setStroke()
        p.stroke()
    }
    // The island, with a song on its way.
    let x = (width - 270) / 2, island = CGMutablePath()
    island.move(to: CGPoint(x: x, y: 0))
    island.addQuadCurve(to: CGPoint(x: x + 10, y: 10), control: CGPoint(x: x + 10, y: 0))
    island.addLine(to: CGPoint(x: x + 10, y: 20))
    island.addQuadCurve(to: CGPoint(x: x + 24, y: 34), control: CGPoint(x: x + 10, y: 34))
    island.addLine(to: CGPoint(x: x + 246, y: 34))
    island.addQuadCurve(to: CGPoint(x: x + 260, y: 20), control: CGPoint(x: x + 260, y: 34))
    island.addLine(to: CGPoint(x: x + 260, y: 10))
    island.addQuadCurve(to: CGPoint(x: x + 270, y: 0), control: CGPoint(x: x + 260, y: 0))
    ctx.addPath(island)
    ctx.setFillColor(rgb(0x050505).cgColor)
    ctx.fillPath()
    let edge = CGMutablePath()
    edge.move(to: CGPoint(x: x + 11.5, y: 20))
    edge.addQuadCurve(to: CGPoint(x: x + 24, y: 32.5), control: CGPoint(x: x + 11.5, y: 32.5))
    edge.addLine(to: CGPoint(x: x + 120, y: 32.5))
    ctx.addPath(edge)
    ctx.setStrokeColor(lime.cgColor)
    ctx.setLineWidth(3)
    ctx.setLineCap(.round)
    ctx.strokePath()
    lime.setFill()
    NSBezierPath(ovalIn: NSRect(x: x + 26, y: 11, width: 10, height: 10)).fill()
    for (i, h) in [9.0, 15, 11].enumerated() { NSBezierPath(roundedRect: NSRect(x: x + 231 + Double(i) * 6, y: 16 - h / 2, width: 3, height: h), xRadius: 1.5, yRadius: 1.5).fill() }

    // From one sign to the other.
    line([(258, 180), (380, 180)], 7, lime)
    line([(358, 158), (382, 180), (358, 202)], 7, lime)
    rgb(0x2F7F88).setFill()
    for (middle, w) in [(170.0, 76.0), (490, 116)] { NSBezierPath(roundedRect: NSRect(x: middle - w / 2, y: 252, width: w, height: 24), xRadius: 12, yRadius: 12).fill() }
    NSGraphicsContext.current!.flushGraphics()
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let folder = CommandLine.arguments[1]
try draw(1, to: folder + "/ground.png")
try draw(2, to: folder + "/ground@2x.png")
