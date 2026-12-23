// The Search tab: a field, and what it finds below: apps, macOS' Settings
// pages, files by name, and the answer to a sum. With nothing typed, a row
// of the apps the user picked and the last things opened from here. Return
// opens, ⌘Return shows a file in the Finder, the arrows move.
//
// The row is Search's own shortcut, not a second Dock: it holds what the
// user put there with its own button, a dot says which of them run (looked
// at when the tab opens), a click opens an app or brings it to the front, and
// dragging one along the row moves it.

import AppKit
import ConduCore

final class SearchPanel: Panel {
    private var query = ""
    private var results: [SearchResult] = []
    private var selected = 0
    private var apps: [SearchResult] = []
    private var files: [String] = []
    private var filesFor = ""
    private var recents: [SearchResult] = []
    /// Recents on a disk that is unplugged: kept in the file, not shown.
    private var away = Set<String>()
    private var loaded = false
    /// The picked apps, all of them; `row` has the ones that are there now.
    private var picked: [SearchResult] = []
    private var row: [SearchResult] = []
    private var running = Set<String>()
    /// The user is choosing the apps of the row.
    private var picking = false
    /// The app of the row that is being dragged, once it has moved.
    private var moved: String?
    private var rowCells: [Rect] = []
    /// How high the list was when it was drawn last.
    private var listH = 0.0
    private var pickedFile: Kept<[SearchResult]> { Kept("apps.json", gate: host.gate) }
    let later = Debounce(0.12)
    private var kept: Kept<[SearchResult]> { Kept("search.json", gate: host.gate) }
    private var sources: SearchSources { host.services.searchSources }

    init(host: PanelHost) {
        super.init(id: .search, host: host)
    }

    override func opened() {
        if !loaded {
            loaded = true
            recents = kept.load([])
            picked = pickedFile.load([])
        }
        query = ""
        picking = false
        moved = nil
        files = []
        filesFor = ""
        selected = 0
        let src = sources
        recents = SearchRecents.existing(recents) { src.exists($0) }
        away = Set(recents.filter { $0.kind != .page && !src.exists($0.target) }.map(\.target))
        lookAtRow()
        refresh()
        src.apps { [weak self] found in
            guard let self = self else { return }
            self.apps = found
            self.picked = AppRow.renamed(self.picked, from: found)
            self.lookAtRow()
            self.refresh()
            self.host.redraw()
        }
    }

    override var keyboardField: String? { "search.q" }

    override func closed() {
        sources.cancelFiles()
        later.cancel()
        apps = []
        files = []
        picking = false
        moved = nil
    }

    /// The picked apps that are there, and which of them run.
    private func lookAtRow() {
        guard host.config.search.apps else {
            row = []
            return
        }
        let src = sources
        row = picked.filter { src.exists($0.target) }
        running = row.isEmpty ? [] : host.services.usage.running(of: row.map(\.target))
    }

    private var modern: Bool {
        if #available(macOS 13, *) { return true }
        return false
    }

    /// Results that arrive later (files, apps) move rows: a row the user went down to stays selected, the top one stays the top.
    private func refresh() {
        let keep = selected > 0 && results.indices.contains(selected) ? results[selected].target : nil
        let q = query.trimmingCharacters(in: .whitespaces)
        if picking {
            results = AppRow.choices(apps, query: q)
        } else if q.isEmpty {
            // What is in the row isn't said twice.
            results = recents.filter { r in !away.contains(r.target) && !row.contains { $0.target == r.target } }
        } else {
            let src = sources
            results = SearchRank.results(query: q, apps: apps, pages: SettingsPages.results(modern: modern),
                                         files: filesFor == q ? files : [], home: NSHomeDirectory()) { src.isFolder($0) }
        }
        if let keep = keep, let at = results.firstIndex(where: { $0.target == keep }) { selected = at }
        selected = clamp(selected, 0, max(0, results.count - 1))
    }

    private func askFiles() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !picking, host.config.search.files, q.count >= 2, Calc.eval(q) == nil else {
            sources.cancelFiles()
            later.cancel()
            return
        }
        later.schedule { [weak self] in
            guard let self = self else { return }
            self.sources.files(q) { [weak self] paths in
                guard let self = self, self.query.trimmingCharacters(in: .whitespaces) == q else { return }
                self.files = paths
                self.filesFor = q
                self.refresh()
                self.host.redraw()
            }
        }
    }

    // MARK: Drawing

    static let rowH = 32.0

    override func draw(_ p: Painter, _ r: Rect) {
        let (top, rest) = r.cutTop(32)
        p.card(top, radius: 10)
        let (glass, fieldArea) = top.inset(dx: 6, dy: 4).cutLeft(24)
        p.symbol("magnifyingglass", in: glass, size: 12, color: p.subtext, weight: .medium)
        p.field("search.q", in: fieldArea.inset(dx: 2, dy: 3), text: query, placeholder: picking ? tr("Find an app") : tr("Apps, settings, files, or a sum"))

        var list = rest.cutTop(6).1
        if picking {
            list = drawPicking(p, list)
        } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
            if host.config.search.apps {
                let (apps, below) = list.cutTop(SearchPanel.appsH)
                drawApps(p, apps)
                list = below.cutTop(4).1
            }
            guard !results.isEmpty else {
                p.empty("magnifyingglass", tr("Search this Mac"), tr("What you open from here is listed next time."), in: list)
                return
            }
            let (head, below) = list.cutTop(18)
            p.heading(tr("Opened lately"), in: head.inset(dx: 6, dy: 0))
            list = below
        }
        let rowH = SearchPanel.rowH
        listH = list.h
        p.scroll(in: list, contentHeight: Double(results.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for (i, item) in results.enumerated() {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH - 2)
                y += rowH
                guard row.maxY > list.y, row.y < list.maxY else { continue }
                if i == selected { p.fill(row, p.veil(0.12), radius: 8) }
                p.hit(row, Action("search.open", item.target))
                let (iconArea, words) = row.inset(dx: 6, dy: 0).cutLeft(28)
                drawIcon(p, item, iconArea.centred(w: 22, h: 22))
                if picking {
                    let on = picked.contains { $0.target == item.target }
                    let (mark, name) = words.inset(dx: 4, dy: 0).cutRight(22)
                    p.text(item.shownName, in: name.cutRight(8).1, size: 12.5, weight: .medium)
                    p.symbol(on ? ["checkmark.circle.fill"] : ["circle"], in: mark, size: 14, color: on ? p.accent : p.subtext)
                    continue
                }
                let detail = item.shownDetail
                let dw = min(words.w * 0.45, p.measure(detail, size: 10.5).w + 2)
                let (detailArea, nameArea) = words.inset(dx: 4, dy: 0).cutRight(dw)
                p.text(item.shownName, in: nameArea.cutRight(8).1, size: 12.5, weight: item.kind == .answer ? .semibold : .medium,
                       digits: item.kind == .answer)
                p.text(detail, in: detailArea, size: 10.5, color: p.subtext, align: .right)
            }
        }
    }

    static let appsH = 62.0

    /// The picked apps, and the button to pick them.
    private func drawApps(_ p: Painter, _ r: Rect) {
        let w = (r.w / Double(AppRow.most + 1)).rounded(.down)
        rowCells = row.indices.map { Rect(x: r.x + Double($0) * w, y: r.y, w: w, h: r.h) }
        func label(_ s: String, _ cell: Rect, _ color: RGBA) {
            p.text(s, in: Rect(x: cell.x + 2, y: cell.y + 40, w: cell.w - 4, h: 14), size: 10.5, color: color, align: .centre)
        }
        for (cell, app) in zip(rowCells, row) {
            p.hit(cell, Action("search.app", app.target), radius: 10)
            drawIcon(p, app, Rect(x: cell.midX - 17, y: cell.y + 4, w: 34, h: 34))
            label(app.name, cell, p.text)
            if running.contains(app.target) { p.circle(cell.midX, cell.y + 57, 1.75, p.accent) }
        }
        let cell = Rect(x: r.x + Double(row.count) * w, y: r.y, w: w, h: r.h)
        p.hit(cell, Action("search.pick"), radius: 10)
        let box = Rect(x: cell.midX - 15, y: cell.y + 6, w: 30, h: 30)
        p.fill(box, p.veil(0.08), radius: 8)
        p.symbol(row.isEmpty ? "plus" : "pencil", in: box, size: 12, color: p.subtext, weight: .medium)
        label(row.isEmpty ? tr("Add") : tr("Edit"), cell, p.subtext)
        if row.isEmpty {
            p.text(tr("Pick the apps you use most. They wait here, one click away."),
                   in: Rect(x: cell.maxX + 6, y: r.y, w: r.maxX - cell.maxX - 12, h: 44), size: 11.5, color: p.subtext, lines: 2)
        }
    }

    /// The head of the list while apps are picked; gives back the list's place.
    private func drawPicking(_ p: Painter, _ r: Rect) -> Rect {
        let (head, below) = r.cutTop(26)
        let done = tr("Done")
        let w = p.measure(done, size: 11.5, weight: .medium).w + 24
        let (button, words) = head.cutRight(w)
        p.button(done, in: button.centred(w: w, h: 22), Action("search.picked"), style: .accent, size: 11.5)
        p.heading(trf("Your apps: {} of {}", row.count, AppRow.most), in: words.inset(dx: 6, dy: 0))
        return below.cutTop(4).1
    }

    private func drawIcon(_ p: Painter, _ item: SearchResult, _ r: Rect) {
        switch item.kind {
        case .app, .file, .folder:
            if let img = sources.icon(item.target) { p.image(img, in: r, fit: true) } else {
                let names = item.kind == .app ? ["app.fill", "app", "square.fill"] : [item.kind == .folder ? "folder" : "doc"]
                p.symbol(names, in: r, size: 14, color: p.subtext)
            }
        case .page: p.symbol(["gearshape.fill", "gearshape", "gear"], in: r, size: 14, color: p.subtext)
        case .web: p.symbol("globe", in: r, size: 14, color: p.subtext)
        case .answer: p.symbol("equal.circle.fill", in: r, size: 16, color: p.accent)
        }
    }

    // MARK: What happens

    private func open(_ i: Int, reveal: Bool) {
        guard results.indices.contains(i) else { return }
        let item = results[i]
        switch item.kind {
        case .app, .file, .folder:
            let url = URL(fileURLWithPath: item.target)
            if reveal { host.reveal(url) } else { host.open(url) }
        case .page:
            if let url = URL(string: item.target) { host.open(url) }
        case .web:
            if let url = SearchRank.webURL(item.target) { host.open(url) }
        case .answer:
            host.services.pasteboard.write(PasteboardContent(text: item.target))
        }
        recents = SearchRecents.adding(item, to: recents)
        kept.save(recents)
        host.collapse()
    }

    /// An app into the row or out of it.
    private func toggle(_ i: Int) {
        guard results.indices.contains(i) else { return }
        selected = i
        let src = sources
        // (A full row says so by its count; nothing is pushed out of it.)
        if let next = AppRow.toggling(results[i], in: picked, exists: { src.exists($0) }) {
            picked = next
            pickedFile.save(picked)
            lookAtRow()
        }
        host.redraw()
    }

    private func pick(_ on: Bool) {
        picking = on
        query = ""
        selected = 0
        scroll.jump(to: 0)
        refresh()
        host.focus("search.q")
        host.redraw()
    }

    override func act(_ action: Action) {
        switch action.id {
        case "search.open":
            guard let i = results.firstIndex(where: { $0.target == action.arg }) else { return }
            if picking { toggle(i) } else { open(i, reveal: false) }
        case "search.app":
            host.open(URL(fileURLWithPath: action.arg))
            host.collapse()
        case "search.pick": pick(true)
        case "search.picked": pick(false)
        default: break
        }
    }

    /// An app of the row follows the pointer along it; let go where it was pressed, it is a click.
    override func press(_ press: Press) {
        guard press.action.id == "search.app" else { return super.press(press) }
        switch press.phase {
        case .down:
            moved = nil
        case .drag:
            let target = press.action.arg
            guard let from = row.firstIndex(where: { $0.target == target }),
                  let to = rowCells.firstIndex(where: { press.x >= $0.x && press.x < $0.maxX }), to != from else { return }
            moved = target
            picked = AppRow.moving(target, to: to, in: picked, shown: row)
            pickedFile.save(picked)
            lookAtRow()
            host.redraw()
        case .up:
            if moved == nil { act(press.action) }
            moved = nil
        }
    }

    override func fieldChanged(_ id: String, _ text: String) {
        guard id == "search.q", text != query else { return }
        query = text
        selected = 0
        scroll.jump(to: 0)
        refresh()
        askFiles()
    }

    override func fieldCommitted(_ id: String, _ text: String) {
        guard id == "search.q" else { return }
        if text != query { fieldChanged(id, text) }
        if picking { toggle(selected) } else { open(selected, reveal: false) }
    }

    override func key(_ key: Key) -> Bool {
        switch key {
        case .down, .tab:
            guard !results.isEmpty else { return false }
            selected = (selected + 1) % results.count
        case .up:
            guard !results.isEmpty else { return false }
            selected = (selected + results.count - 1) % results.count
        case .enter(let command):
            if picking { toggle(selected) } else { open(selected, reveal: command) }
            return true
        default:
            return false
        }
        scroll.reveal(top: Double(selected) * SearchPanel.rowH, height: SearchPanel.rowH, view: listH)
        return true
    }

    override func debugState() -> [String: Any] {
        // A file's name is the user's own: only that it is a file is told.
        let names = results.map { r -> String in
            r.kind == .file || r.kind == .folder ? r.kind.rawValue : "\(r.kind.rawValue):\(r.kind == .web ? r.target : r.name)"
        }
        return ["query": query, "results": names, "selected": selected, "apps": apps.count, "recents": recents.count, "files": files.count,
                "row": row.map(\.name), "running": row.filter { running.contains($0.target) }.map(\.name), "picking": picking]
    }
}
