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
    /// The file being dragged out. (The list may get shorter meanwhile.)
    private var dragged: String?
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
        let (head, body) = r.cutTop(26)
        p.heading(shelf.paths.isEmpty ? tr("File shelf") : "\(tr("File shelf")) · \(shelf.paths.count)", in: head.inset(dx: 4, dy: 0).cutRight(200).1)
        // What dragging out does.
        var x = head.maxX
        if !shelf.paths.isEmpty {
            let clear = tr("Clear")
            let cw = p.measure(clear, size: 11.5, weight: .medium).w + 22
            p.button(clear, in: Rect(x: x - cw, y: head.y + 1, w: cw, h: 24), Action("shelf.clear"), size: 11.5)
            x -= cw + 10
        }
        let moveW = p.measure(tr("Move"), size: 11.5, weight: .medium).w + 20
        let copyW = p.measure(tr("Copy"), size: 11.5, weight: .medium).w + 20
        p.chip(tr("Move"), x: x - moveW, y: head.y + 1, h: 24, Action("shelf.mode", "move"), selected: shelf.move)
        p.chip(tr("Copy"), x: x - moveW - 4 - copyW, y: head.y + 1, h: 24, Action("shelf.mode", "copy"), selected: !shelf.move)

        let area = body.cutTop(6).1
        guard !shelf.paths.isEmpty else {
            p.empty("tray", tr("Nothing on the shelf"), tr("Drag files onto the island. They wait here until you drag them out again."), in: area)
            return
        }
        let columns = max(3, Int(area.w / 92))
        let cellW = (area.w - 5) / Double(columns), cellH = 78.0
        let rows = (shelf.paths.count + columns - 1) / columns
        p.scroll(in: area, contentHeight: Double(rows) * cellH, &scroll) { offset in
            for (i, path) in shelf.paths.enumerated() {
                let cell = Rect(x: area.x + cellW * Double(i % columns), y: area.y - offset + cellH * Double(i / columns), w: cellW, h: cellH)
                    .inset(dx: 3, dy: 3)
                guard cell.maxY > area.y, cell.y < area.maxY else { continue }
                p.hit(cell, Action("shelf.item", String(i)), radius: 10, draggable: true)
                let icon = Rect(x: cell.midX - 18, y: cell.y + 6, w: 36, h: 36)
                if there.contains(path), let img = host.services.files.icon(path) { p.image(img, in: icon, fit: true) } else {
                    p.symbol("doc", in: icon, size: 22, color: p.subtext)
                }
                p.text((path as NSString).lastPathComponent, in: Rect(x: cell.x + 4, y: icon.maxY + 4, w: cell.w - 8, h: 26), size: 10.5,
                       align: .centre, lines: 2)
                p.iconButton("xmark", in: Rect(x: cell.maxX - 20, y: cell.y + 2, w: 18, h: 18), Action("shelf.remove", String(i)), size: 7.5,
                             color: p.subtext.alpha(0.8))
            }
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "shelf.mode":
            shelf.move = action.arg == "move"
        case "shelf.clear":
            shelf.paths.removeAll()
        case "shelf.remove":
            guard let i = Int(action.arg), shelf.paths.indices.contains(i) else { return }
            shelf.paths.remove(at: i)
        case "shelf.item":
            // A click shows the file in the Finder.
            guard let i = Int(action.arg), shelf.paths.indices.contains(i) else { return }
            host.reveal(URL(fileURLWithPath: shelf.paths[i]))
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
        guard action.id == "shelf.item", let i = Int(action.arg), shelf.paths.indices.contains(i) else { return [] }
        dragged = shelf.paths[i]
        return [URL(fileURLWithPath: shelf.paths[i]) as NSURL]
    }

    override func dragOperations(_ action: Action) -> NSDragOperation {
        shelf.move ? .move : .copy
    }

    override func dragEnded(_ action: Action, operation: NSDragOperation) {
        // Moved away: it has left the shelf. Copied: it stays for the next place.
        guard shelf.move, operation.contains(.move), let path = dragged else { return }
        shelf.paths.removeAll { $0 == path }
        kept.save(shelf)
        host.redraw()
    }

    override func debugState() -> [String: Any] {
        load()
        return ["count": shelf.paths.count, "move": shelf.move, "names": shelf.paths.map { ($0 as NSString).lastPathComponent }]
    }
}
