// The File shelf tab: files dropped on the island wait here until they are
// dragged out again, into a folder or another app. Only where they are is
// kept (shelf.json); the files themselves stay where they were.

import AppKit
import ConduCore

final class ShelfPanel: Panel {
    private var shelf = Shelf()
    private var loaded = false
    /// The files that were in their place when it was last looked: only these are asked for their icon.
    private var there: Set<String> = []
    /// They are being looked for; and whether that was asked for again meanwhile, or a file came in.
    private var looking = false, again = false
    private var kept: Kept<Shelf> { Kept("shelf.json", gate: host.gate) }

    init(host: PanelHost) {
        super.init(id: .shelf, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        shelf = kept.load(Shelf())
    }

    override func opened() {
        load()
        look()
    }

    /// A file that was moved or deleted elsewhere is no longer on the shelf. Looked for in the background: a disk
    /// that is out of reach (on the network) can hold the answer up for long, so one look at a time.
    private func look() {
        again = looking
        guard !looking else { return }
        looking = true
        let files = host.services.files, work = host.services.work, paths = shelf.paths
        work.run { [weak self] in
            var left = Shelf(paths: paths), there: Set<String> = []
            _ = left.dropMissing {
                guard files.exists($0) else { return false }
                there.insert($0)
                return true
            }
            work.main {
                guard let self = self else { return }
                self.looking = false
                guard !self.again else { return self.look() }
                self.there = there
                let gone = Set(paths).subtracting(left.paths)
                if !gone.isEmpty {
                    self.shelf.paths.removeAll(where: gone.contains)
                    self.kept.save(self.shelf)
                }
                self.host.redraw()
            }
        }
    }

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        if filesHeld {
            p.edge(1)
            p.quiet(tr("Drop here"), tr("They wait here until you drag them out again."), in: r)
            return
        }
        guard !shelf.paths.isEmpty else {
            p.quiet(tr("Nothing on the shelf"), tr("Drag files onto the island. They wait here until you drag them out again."), in: r)
            return
        }
        let wide = r.w >= 560
        let (side, rest) = r.cutLeft(wide ? 156 : 150)
        drawStanding(p, side)
        let area = rest.cutLeft(wide ? 24 : 12).1
        let columns = max(3, Int(area.w / 92))
        let cellW = (area.w - 5) / Double(columns), cellH = 90.0
        let rows = (shelf.paths.count + columns - 1) / columns
        p.scroll(in: area, contentHeight: Double(rows) * cellH, &scroll) { offset in
            for (i, path) in shelf.paths.enumerated() {
                let cell = Rect(x: area.x + cellW * Double(i % columns), y: area.y - offset + cellH * Double(i / columns), w: cellW, h: cellH)
                    .inset(dx: 3, dy: 2)
                guard cell.maxY > area.y, cell.y < area.maxY else { continue }
                // By its path, not its place: the list can get shorter under a press (see `look`).
                p.hit(cell, Action("shelf.item", path), radius: 16, draggable: true)
                let icon = Rect(x: cell.midX - 22, y: cell.y + 7, w: 44, h: 44)
                if there.contains(path), let img = host.services.files.icon(path) { p.image(img, in: icon, fit: true) } else {
                    p.symbol("doc", in: icon, size: 26, color: p.subtext)
                }
                p.text((path as NSString).lastPathComponent, in: Rect(x: cell.x + 4, y: icon.maxY + 3, w: cell.w - 8, h: 29), size: 11,
                       align: .centre, lines: 2, top: true)
                // What takes it off shows under the pointer.
                let off = Rect(x: cell.maxX - 23, y: cell.y + 3, w: 20, h: 20)
                p.hit(off, Action("shelf.remove", path), radius: 10)
                if pointedAt(p) == path { p.symbol("xmark", in: off, size: 9, color: p.subtext, weight: .medium) }
            }
        }
    }

    private func pointedAt(_ p: Painter) -> String? {
        p.hovered.flatMap { ["shelf.item", "shelf.remove"].contains($0.id) ? $0.arg : nil }
    }

    /// How many there are, or the one under the pointer; what dragging out does, and what clears the shelf.
    private func drawStanding(_ p: Painter, _ r: Rect) {
        let h = p.figure(String(shelf.paths.count), in: Rect(x: r.x, y: r.y + 4, w: r.w, h: 46), size: 64) + 12
        let (foot, top) = r.cutBottom(64)
        let words = top.cutTop(h).1
        if let path = pointedAt(p) {
            let name = (path as NSString).lastPathComponent, nameH = p.measure(name, size: 13, weight: .semibold, width: r.w, lines: 2).h
            p.text(name, in: words.cutTop(nameH).0, size: 13, weight: .semibold, lines: 2, top: true)
            p.text(SearchRank.shortFolder((path as NSString).deletingLastPathComponent, home: NSHomeDirectory()), in: words.cutTop(nameH + 2).1.cutTop(30).0,
                   size: 11, color: p.subtext, lines: 2, top: true)
        } else {
            let shelf = tr("File shelf")
            p.text(shelf, in: words.cutTop(18).0, size: p.size(of: shelf, upTo: 14, in: r.w, weight: .semibold), weight: .semibold)
        }
        let (both, below) = foot.cutTop(28)
        p.fill(both, p.veil(0.10), radius: 14)
        for (half, word, mode) in zip(both.columns(2, gap: 0), [("Copy", "copy"), ("Move", "move")]).map({ ($0, tr($1.0), $1.1) }) {
            p.button(word, in: half, Action("shelf.mode", mode), style: shelf.move == (mode == "move") ? .accent : .plain,
                     size: p.size(of: word, upTo: 12, in: half.w - 17))
        }
        let clear = tr("Clear"), w = min(r.w, p.measure(clear, size: 12, weight: .medium).w + 42)
        p.button(clear, in: below.cutBottom(28).0.cutLeft(w).0, Action("shelf.clear"), symbol: "trash")
    }

    override func act(_ action: Action) {
        switch action.id {
        case "shelf.mode":
            shelf.move = action.arg == "move"
        case "shelf.clear":
            shelf.paths.removeAll()
        case "shelf.remove":
            shelf.paths.removeAll { $0 == action.arg }
        case "shelf.item":
            // A click shows the file in the Finder.
            if shelf.paths.contains(action.arg) { host.reveal(URL(fileURLWithPath: action.arg)) }
            return
        default: return
        }
        kept.save(shelf)
        host.redraw()
    }

    // MARK: Files coming in and going out

    override func accepts(_ urls: [URL]) -> Bool {
        urls.contains { $0.isFileURL }
    }

    override func dropped(_ urls: [URL]) {
        load()
        let paths = urls.filter(\.isFileURL).map(\.path)
        there.formUnion(paths)
        again = looking
        if shelf.add(paths) > 0 {
            kept.save(shelf)
            scroll.jump(to: 0)
        }
        host.redraw()
    }

    override func dragItems(_ action: Action) -> [NSPasteboardWriting] {
        guard action.id == "shelf.item", shelf.paths.contains(action.arg) else { return [] }
        return [URL(fileURLWithPath: action.arg) as NSURL]
    }

    override func dragOperations(_ action: Action) -> NSDragOperation {
        shelf.move ? .move : .copy
    }

    override func dragEnded(_ action: Action, operation: NSDragOperation) {
        // Moved away: it has left the shelf. Copied: it stays for the next place.
        guard shelf.move, operation.contains(.move) else { return }
        shelf.paths.removeAll { $0 == action.arg }
        kept.save(shelf)
        host.redraw()
    }

    override func debugState() -> [String: Any] {
        load()
        return ["count": shelf.paths.count, "move": shelf.move, "names": shelf.paths.map { ($0 as NSString).lastPathComponent }]
    }
}
