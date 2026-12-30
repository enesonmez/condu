// The AI tab: the assistants of `AILinks` and the user's own, a click away. A
// tile only opens the page or starts the app; Condu itself sends them nothing.

import AppKit
import ConduCore

final class AIPanel: Panel {
    init(host: PanelHost) {
        super.init(id: .ai, host: host)
    }

    private var tiles: [AITile] {
        let files = host.services.files
        return AILinks.tiles(host.config.ai) { files.exists($0) }
    }

    override func draw(_ p: Painter, _ r: Rect) {
        let tiles = self.tiles
        guard !tiles.isEmpty else {
            p.quiet(tr("No assistants shown"), tr("Choose which ones in Settings."), in: r)
            return
        }
        let columns = tiles.count <= 10 ? 5 : 7
        let rows = (tiles.count + columns - 1) / columns
        let cellH = min(r.h / Double(rows), 96)
        let top = r.y + (r.h - cellH * Double(rows)) / 2
        for (i, tile) in tiles.enumerated() {
            let cell = Rect(x: r.x + r.w / Double(columns) * Double(i % columns), y: top + cellH * Double(i / columns),
                            w: r.w / Double(columns), h: cellH).inset(dx: 3, dy: 3)
            let open = Action("ai.open", String(i)), here = p.hovered == open
            p.hit(cell, open, radius: 20)
            let nameH = 16.0
            let side = min(cell.h - nameH - 14, rows <= 2 ? 36 : 26)
            let icon = Rect(x: cell.midX - side / 2, y: cell.y + (cell.h - side - nameH - 6) / 2, w: side, h: side)
            switch tile.face {
            case .brand(let name):
                if !p.brand(name, in: icon) { p.symbol("sparkles", in: icon, size: side * 0.7, color: p.accent) }
            case .app(let path):
                if let img = host.services.files.icon(path) { p.image(img, in: icon, fit: true) } else {
                    p.symbol(["app.fill", "app"], in: icon, size: side * 0.75, color: p.subtext)
                }
            case .site:
                p.symbol("globe", in: icon, size: side * 0.75, color: p.subtext)
            }
            p.text(tile.name, in: Rect(x: cell.x + 2, y: icon.maxY + 6, w: cell.w - 4, h: nameH),
                   size: max(9, p.size(of: tile.name, upTo: 11.5, in: cell.w - 4, weight: .semibold)), weight: here ? .semibold : .medium,
                   color: here ? p.text : p.subtext, align: .centre)
        }
    }

    override func act(_ action: Action) {
        guard action.id == "ai.open", let i = Int(action.arg), tiles.indices.contains(i) else { return }
        let tile = tiles[i]
        if AILinks.isSite(tile.target) {
            guard let url = URL(string: tile.target) else { return }
            host.open(url)
        } else {
            host.open(URL(fileURLWithPath: tile.target))
        }
        host.collapse()
    }

    override func debugState() -> [String: Any] {
        ["tiles": tiles.map(\.name)]
    }
}
