// The moving picture at the top of the README: the island comes out of the notch, goes through six tabs and closes
// over a song that plays. No screen is recorded: the tabs are the drawing tests' pictures (`Tour.tabs`, made before
// by `make shots`), the movement is the app's own, the pointer is drawn here. `scripts/pictures.sh` runs it and
// makes the frames into docs/pictures/tour.gif.

import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

/// The folder with the pictures of `make shots`.
private let shots = ProcessInfo.processInfo.environment["CONDU_TOUR"] ?? ""

@Suite(.enabled(if: !shots.isEmpty, "scripts/pictures.sh runs it")) struct Tour {
    private static let tabs: [(id: PanelID, shot: String)] = [
        (.calendar, "calendar/with-events"), (.notes, "notes/tidy"), (.clipboard, "clipboard/all"), (.wallpapers, "wallpapers/chosen"),
        (.taskmgr, "taskmgr/by-cpu"), (.music, "music/lyrics"),
    ]
    private static let fps = 25.0, size = (w: 840.0, h: 472.5)

    /// The island in the picture `name`, without the landscape around it.
    private func cut(_ name: String, side: Double, _ island: Rect) throws -> CGImage {
        let data = try Data(contentsOf: URL(fileURLWithPath: "\(shots)/\(name).png")), image = try #require(NSBitmapImageRep(data: data)?.cgImage)
        return try #require(image.cropping(to: CGRect(x: side * 2, y: 0, width: island.w * 2, height: island.h * 2)))
    }

    @Test func fromTheNotchThroughSixTabsAndBack() throws {
        let (w, h) = Tour.size, notch = Draw.notch
        let screen = ScreenInfo(id: "tour", width: w, height: h, notchX: (w - notch.notchWidth) / 2, notchWidth: notch.notchWidth,
                                notchHeight: notch.notchHeight, menuBarHeight: notch.menuBarHeight)
        let shut = Placement.layout(screen, IslandConfig(), .idle), open = Placement.layout(screen, IslandConfig(), .expanded),
            song = Placement.layout(screen, IslandConfig(), .music)
        let tabs = try Tour.tabs.map { try cut($0.shot, side: Draw.around.side, open.rect) }
        let playing = try cut("music/closed-notch-title", side: Draw.around.side * 0.7, song.rect)
        func shape(_ l: IslandLayout) -> ShapeAnim.Shape { .init(rect: l.rect, radius: l.radius, shoulder: l.shoulder) }

        // When it opens, when the second tab comes, how long each stays; the pointer is on a tab as it is pressed.
        let openAt = 1.2, first = 3.2, each = 2.0, leave = first + Double(tabs.count - 1) * each, closeAt = leave + 0.7, end = closeAt + 2.4
        let places = TabRow.places(PanelID.standard.count, open.tabRooms), rest = (x: w * 0.77, y: h * 0.86)
        var way: [(at: Double, x: Double, y: Double)] = [(0, rest.x, rest.y), (0.3, rest.x, rest.y), (1.0, w / 2 + 112, 18)]
        for (i, tab) in Tour.tabs.enumerated().dropFirst() {
            let at = first + Double(i - 1) * each, to = places[try #require(PanelID.standard.firstIndex(of: tab.id))]
            way += [(at - 0.6, way.last!.x, way.last!.y), (at - 0.06, open.rect.x + to.midX, to.midY + 2)]
        }
        way += [(leave, way.last!.x, way.last!.y), (leave + 0.6, rest.x, rest.y)]
        func pointer(_ t: Double) -> (x: Double, y: Double) {
            guard let n = way.firstIndex(where: { $0.at > t }), n > 0 else { return rest }
            let a = way[n - 1], b = way[n], u = (t - a.at) / (b.at - a.at), e = u * u * (3 - 2 * u)
            return (a.x + (b.x - a.x) * e, a.y + (b.y - a.y) * e)
        }

        let out = URL(fileURLWithPath: "\(shots)/tour")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        var anim = ShapeAnim(), state = 0   // 0 shut, 1 open, 2 closed again
        anim.jump(to: shape(shut))
        for f in 0..<Int(end * Tour.fps) {
            let t = Double(f) / Tour.fps
            if state == 0, t >= openAt { (state, _) = (1, anim.go(to: shape(open))) }
            if state == 1, t >= closeAt { (state, _) = (2, anim.go(to: shape(song))) }
            // As finely as on the screen.
            for _ in 0..<4 { anim.step(1 / Tour.fps / 4) }
            let cur = anim.current, goal = anim.goal.rect.h
            // What is in the island comes in as it reaches its size.
            let come = anim.settled ? 1 : clamp(1 - abs(goal - cur.rect.h) / max(1, abs(goal - anim.from.rect.h)), 0, 1)
            let made = Painter.picture(width: w, height: h, scale: 1280 / w, theme: Draw.readme) { p in
                let path = IslandShape.path(cur.rect, radius: cur.radius, shoulder: cur.shoulder, hanging: true)
                func put(_ image: CGImage, _ r: Rect, _ alpha: Double) {
                    p.ctx.saveGState()
                    p.ctx.interpolationQuality = .high
                    p.ctx.setAlpha(CGFloat(alpha))
                    p.ctx.translateBy(x: CGFloat(r.x), y: CGFloat(r.maxY))
                    p.ctx.scaleBy(x: 1, y: -1)
                    p.ctx.draw(image, in: CGRect(x: 0, y: 0, width: r.w, height: r.h))
                    p.ctx.restoreGState()
                }
                Draw.backdrop(p, w: w, h: h, shape: path, theme: Draw.readme)
                p.ctx.saveGState()
                p.ctx.addPath(path)
                p.ctx.clip()
                switch state {
                case 0:
                    p.text("Mon 7", in: shut.leftEar.offset(dx: shut.rect.x, dy: 0), size: 11.5, weight: .medium, color: p.subtext, align: .centre)
                    p.text("9:41", in: shut.rightEar.offset(dx: shut.rect.x, dy: 0), size: 11.5, weight: .semibold, align: .centre, digits: true)
                case 1: put(tabs[clamp(Int(((t - first) / each).rounded(.down)) + 1, 0, tabs.count - 1)], open.rect, come * come)
                default: put(playing, song.rect, come * come)
                }
                p.ctx.restoreGState()
                // The screen has no pixels there.
                p.fill(Rect(x: screen.notchX, y: -8, w: screen.notchWidth, h: screen.notchHeight + 8), RGBA(0, 0, 0), radius: 8)
                draw(p, pointer(t))
            }.image
            try #require(made.flatMap(Painter.png)).write(to: out.appendingPathComponent(String(format: "%04d.png", f)))
        }
    }

    /// The pointer as macOS draws it: black with a white edge.
    private func draw(_ p: Painter, _ at: (x: Double, y: Double)) {
        let arrow = CGMutablePath()
        arrow.addLines(between: [(0.0, 0.0), (0, 16.5), (3.8, 12.9), (6.2, 18.6), (8.6, 17.6), (6.2, 12.0), (11.4, 12.0)].map {
            CGPoint(x: at.x + $0.0 * 1.3, y: at.y + $0.1 * 1.3)
        })
        arrow.closeSubpath()
        p.ctx.saveGState()
        p.ctx.setLineJoin(.round)
        p.ctx.setLineWidth(2.6)
        p.ctx.setStrokeColor(RGBA.white.cg)
        p.ctx.addPath(arrow)
        p.ctx.strokePath()
        p.ctx.addPath(arrow)
        p.ctx.setFillColor(RGBA(0, 0, 0).cg)
        p.ctx.fillPath()
        p.ctx.restoreGState()
    }
}
