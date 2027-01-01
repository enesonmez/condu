// What Condu itself has to say, in the open island in place of a tab: at the
// first start, which tabs the user wants, and when a newer Condu is out, what
// it brings. Both are `Panel`s without a place in the row of tabs, led to by a
// popup of one sentence (`IslandController.page`). As drawn in design/talk.py.

import AppKit
import ConduCore

/// Every tab is on, so that nobody misses one; a click switches one off, at once and in config.toml.
final class FirstPage: Panel {
    private let done: () -> Void

    /// (It has no tab: the id is asked for nowhere.)
    init(host: PanelHost, done: @escaping () -> Void) {
        self.done = done
        super.init(id: .music, host: host)
    }

    /// It waits for the pointer, a minute at the most: where the pointer goes then is what the user learns.
    static var popup: Popup {
        var p = Popup(kind: .message, symbols: ["sparkles"], title: tr("Condu is here"), body: tr("Bring the pointer here to open it"),
                      action: Action("first"), canWait: true, key: "first")
        p.staysMs = 60_000
        return p
    }

    override func draw(_ p: Painter, _ r: Rect) {
        let shown = host.config.panelOrder, key = shown.contains(.search) ? Hotkeys.shown(host.config.search.hotkey) : ""
        var (head, rest) = r.cutTop(44)
        rest = rest.cutTop(10).1
        if !key.isEmpty {
            let w = p.measure(key, size: 12, weight: .bold).w + 18, (cap, left) = head.cutRight(w)
            let says = tr("Search from anywhere"), sw = min(left.w * 0.45, p.measure(says, size: 12.5, weight: .medium).w + 1), (words, title) = left.cutRight(sw + 8)
            p.fill(cap.centred(w: w, h: 22), p.veil(0.12), radius: 7)
            p.text(key, in: cap, size: 12, weight: .bold, align: .centre)
            p.text(says, in: words.cutRight(8).1, size: p.size(of: says, upTo: 12.5, in: sw), weight: .medium, color: p.subtext, align: .right)
            head = title.cutRight(12).1
        }
        let h = p.headline(tr("Which tabs do you want?"), in: head, size: 24)
        p.text(tr("Click the ones to switch off."), in: Rect(x: head.x, y: head.y + h, w: head.w, h: 17), size: 12.5, color: p.subtext)

        // Four in a row, or three where the island is narrow; the last place is the button's.
        let gap = 6.0, across = rest.w < 560 ? 3 : 4, rows = Double(PanelID.standard.count / across + 1)
        let w = (rest.w - gap * Double(across - 1)) / Double(across), ch = min(30, (rest.h - gap * (rows - 1)) / rows)
        func place(_ i: Int) -> Rect { Rect(x: rest.x + Double(i % across) * (w + gap), y: rest.y + Double(i / across) * (ch + gap), w: w, h: ch) }
        for (i, id) in PanelID.standard.enumerated() {
            let cell = place(i), on = shown.contains(id), name = tr(id.title)
            p.fill(cell, p.veil(on ? 0.12 : 0.04), radius: ch / 2)
            p.hit(cell, Action("first.tab", id.rawValue), radius: ch / 2)
            let (sign, words) = cell.inset(dx: 8, dy: 0).cutLeft(18), (check, label) = words.cutRight(14)
            p.symbol(id.symbols, in: sign, size: 12.5, color: on ? p.accent : p.subtext, weight: .medium)
            // (A long name goes on a second line, where there is room for one, before it gets too small to read.)
            let room = label.cutLeft(4).1, fit = p.size(of: name, upTo: 11.5, in: room.w - 1, weight: .semibold), two = fit < 10 && ch >= 28
            p.text(name, in: room, size: two ? 10 : fit, weight: on ? .semibold : .medium, color: on ? p.text : p.subtext, lines: two ? 2 : 1)
            if on { p.symbol("checkmark", in: check, size: 9.5, color: p.accent, weight: .bold) }
        }
        p.button(tr("OK"), in: place(PanelID.standard.count), Action("first.done"), style: .accent, size: 12.5)
    }

    override func act(_ action: Action) {
        switch action.id {
        case "first.tab":
            let shown = host.config.panelOrder
            guard let id = PanelID(rawValue: action.arg), let row = SettingsModel.row("\(SettingsModel.tabsTable).\(id.rawValue)"),
                  // One has to stay: an island without tabs has nothing to open.
                  shown != [id], let e = SettingsModel.edit(row, .bool(!shown.contains(id)), config: host.config) else { return }
            host.setConfig(table: e.table, key: e.key, value: e.literal)
        case "first.done": done()
        default: break
        }
    }

    override func debugState() -> [String: Any] { ["page": "first"] }
}

/// What a newer Condu brings, before it is fetched: at most three things, in the user's language.
final class UpdatePage: Panel {
    private let updater: Updater, feed: UpdateFeed, install: () -> Void

    /// (It has no tab: the id is asked for nowhere.)
    init(host: PanelHost, updater: Updater, feed: UpdateFeed, install: @escaping () -> Void) {
        (self.updater, self.feed, self.install) = (updater, feed, install)
        super.init(id: .music, host: host)
    }

    override func draw(_ p: Painter, _ r: Rect) {
        var (left, card) = r.cutLeft(min(220, r.w * 0.38))
        card = card.cutLeft(24).1
        left = left.inset(dx: 0, dy: 4)
        let h = p.headline("Condu \(feed.version)", in: left, size: 32)
        p.text(trf("You have {}", conduVersion), in: Rect(x: left.x, y: left.y + h + 3, w: left.w, h: 18), size: 13.5, weight: .medium, color: p.subtext)

        var title = tr("Install and restart"), says = tr("Your settings and data stay."), ink = p.subtext, free = true
        switch updater.state {
        case .installing: (title, says, free) = (tr("Installing…"), tr("Condu opens again in a moment."), false)
        case .failed(let why): (title, says, ink) = (tr("Try again"), AppServices.updateTrouble(why), Painter.orange)
        default: break
        }
        let (bottom, above) = left.cutBottom(28)
        let bw = min(left.w, p.measure(title, size: 12.5, weight: .medium).w + 28)
        p.button(title, in: Rect(x: bottom.x, y: bottom.y, w: bw, h: 28), Action("update.install"), style: free ? .accent : .soft,
                 size: p.size(of: title, upTo: 12.5, in: bw - 16), enabled: free)
        let sh = p.measure(says, size: 12.5, weight: .medium, width: left.w, lines: 3).h
        p.text(says, in: above.cutBottom(8).1.cutBottom(sh).0, size: 12.5, weight: .medium, color: ink, lines: 3, top: true)

        p.card(card, radius: 20)
        let inner = card.inset(dx: 18, dy: 12), brings = feed.brings(I18n.shared.lang)
        let (more, list) = inner.cutBottom(24)
        let all = tr("Every change"), aw = p.measure(all, size: 12, weight: .medium).w + 36
        p.button(all, in: Rect(x: more.maxX - aw + 8, y: more.y, w: aw, h: 24), Action("update.changes"), style: .plain, symbol: "arrow.up.right")
        // (A feed without lines, or with some that aren't the makers' own.)
        let lines = brings.isEmpty ? [(title: all, detail: tr("On GitHub, in English."))] : brings
        let heights = lines.map { (p.measure($0.title, size: 13.5, weight: .semibold, width: list.w, lines: 2).h, p.measure($0.detail, size: 12, width: list.w, lines: 3).h) }
        let tall = heights.reduce(-10) { $0 + $1.0 + $1.1 + 10 }
        p.scroll(in: list, contentHeight: tall, &scroll) { offset in
            var y = list.y - offset
            for (line, h) in zip(lines, heights) {
                p.text(line.title, in: Rect(x: list.x, y: y, w: list.w, h: h.0), size: 13.5, weight: .semibold, lines: 2, top: true)
                p.text(line.detail, in: Rect(x: list.x, y: y + h.0, w: list.w, h: h.1), size: 12, color: p.subtext, lines: 3, top: true)
                y += h.0 + h.1 + 10
            }
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "update.install": install()
        case "update.changes": AppServices.changes.map(host.open)
        default: break
        }
    }

    override func debugState() -> [String: Any] { ["page": "update", "brings": feed.brings(I18n.shared.lang).map(\.title)] }
}
