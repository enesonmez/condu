// The Search tab: a field, and what it finds below: apps, macOS' Settings
// pages, files by name, and the answer to a sum. With nothing typed, the
// last things opened from here. Return opens, ⌘Return shows a file in the
// Finder, the arrows move.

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
    private var loaded = false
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
        }
        query = ""
        files = []
        filesFor = ""
        selected = 0
        let src = sources
        recents = SearchRecents.existing(recents) { src.exists($0) }
        refresh()
        src.apps { [weak self] found in
            guard let self = self else { return }
            self.apps = found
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
    }

    private var modern: Bool {
        if #available(macOS 13, *) { return true }
        return false
    }

    private func refresh() {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty {
            results = recents
        } else {
            let src = sources
            results = SearchRank.results(query: q, apps: apps, pages: SettingsPages.results(modern: modern),
                                         files: filesFor == q ? files : [], home: NSHomeDirectory()) { src.isFolder($0) }
        }
        selected = clamp(selected, 0, max(0, results.count - 1))
    }

    private func askFiles() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard host.config.search.files, q.count >= 2, Calc.eval(q) == nil else {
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
        p.field("search.q", in: fieldArea.inset(dx: 2, dy: 3), text: query, placeholder: tr("Apps, settings, files, or a sum"), focus: false)

        var list = rest.cutTop(6).1
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            guard !results.isEmpty else {
                p.empty("magnifyingglass", tr("Search this Mac"), tr("What you open from here is listed next time."), in: list)
                return
            }
            let (head, below) = list.cutTop(18)
            p.heading(tr("Opened lately"), in: head.inset(dx: 6, dy: 0))
            list = below
        }
        let rowH = SearchPanel.rowH
        p.scroll(in: list, contentHeight: Double(results.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for (i, item) in results.enumerated() {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH - 2)
                y += rowH
                guard row.maxY > list.y, row.y < list.maxY else { continue }
                if i == selected { p.fill(row, p.veil(0.12), radius: 8) }
                p.hit(row, Action("search.open", String(i)))
                let (iconArea, words) = row.inset(dx: 6, dy: 0).cutLeft(28)
                drawIcon(p, item, iconArea.centred(w: 22, h: 22))
                let detail = item.shownDetail
                let dw = min(words.w * 0.45, p.measure(detail, size: 10.5).w + 2)
                let (detailArea, nameArea) = words.inset(dx: 4, dy: 0).cutRight(dw)
                p.text(item.shownName, in: nameArea.cutRight(8).1, size: 12.5, weight: item.kind == .answer ? .semibold : .medium,
                       digits: item.kind == .answer)
                p.text(detail, in: detailArea, size: 10.5, color: p.subtext, align: .right)
            }
        }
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

    override func act(_ action: Action) {
        if action.id == "search.open", let i = Int(action.arg) { open(i, reveal: false) }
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
        open(selected, reveal: false)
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
            open(selected, reveal: command)
            return true
        default:
            return false
        }
        scroll.reveal(top: Double(selected) * SearchPanel.rowH, height: SearchPanel.rowH, view: 160)
        return true
    }

    override func debugState() -> [String: Any] {
        // A file's name is the user's own: only that it is a file is told.
        let names = results.map { r -> String in
            r.kind == .file || r.kind == .folder ? r.kind.rawValue : "\(r.kind.rawValue):\(r.kind == .web ? r.target : r.name)"
        }
        return ["results": names, "selected": selected, "apps": apps.count, "recents": recents.count, "files": files.count]
    }
}
