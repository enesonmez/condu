// The Clipboard tab: what was copied (text, links, pictures, files), to copy
// back, pin, search or drag out. The history is kept in the data folder
// (clipboard.json, pictures in clipboard/). What a password manager marks as
// private is not kept at all, unless the user asks for it; then its text is sealed
// (a picture or files of such a copy are never kept).

import AppKit
import ConduCore

final class ClipboardPanel: Panel {
    private var store = ClipStore() { didSet { found = nil } }
    private var loaded = false
    private var tab = ClipStore.Tab.all { didSet { found = nil } }
    private var query = "" { didSet { found = nil } }
    /// What the list shows, until one of the three above changes: searching a long history takes too long for every draw.
    private var found: [ClipItem]?
    private var timer: Timer?
    private var lastCount = -1
    /// The change that had nothing to take when it was looked at, and how often by now.
    private var empty = (count: -1, looks: 0)
    /// An app may empty the clipboard first and fill it a moment later, without another change (WhatsApp with a
    /// picture: about 0.2 s). So a change with nothing in it is looked at this many times more before it is let go.
    static let looksAgain = 3
    private let saver = Debounce(0.6)
    private var thumbs: [String: NSImage] = [:]
    /// The files a small picture was asked for, so that each is asked for once; and which opening of the tab asked.
    private var asked: Set<String> = []
    private var sitting = 0
    /// A picture is being made off the main thread: what is copied next waits, so the list stays in the order of copying.
    private var making = false
    /// Counts the times the history stopped, so that a picture made before that is let go.
    private var turn = 0
    private var kept: Kept<ClipStore> { Kept("clipboard.json", gate: host.gate) }
    private var folder: URL { host.gate.dataDir.appendingPathComponent("clipboard", isDirectory: true) }
    private var board: Clipboard { host.services.pasteboard }
    private var sealer: Sealer { host.services.sealer(host.gate) }

    /// The longest text kept; more is cut off.
    static let longestText = 100_000
    /// How large a small picture is made, by its longest side: the shorter one fills the list's 32 points, also of a strip.
    static func thumbSide(_ w: Int, _ h: Int) -> Int { min(1024, 64 * max(w, h, 1) / max(1, min(w, h))) }

    init(host: PanelHost) {
        super.init(id: .clipboard, host: host)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        store = kept.load(ClipStore())
    }

    private func save() {
        kept.save(store)
    }

    // MARK: Watching the clipboard

    override func start() {
        load()
        sweep()
        watch()
    }

    /// Takes away pictures the list doesn't know: Condu ended between writing one and the list. (Not while an unreadable
    /// list lies aside: they may be its own.)
    private func sweep() {
        let fm = FileManager.default
        func names(_ url: URL) -> [String] { (try? fm.contentsOfDirectory(atPath: url.path)) ?? [] }
        guard !names(host.gate.dataDir).contains(where: { $0.hasPrefix("clipboard.json") && $0.hasSuffix(".bad") }) else { return }
        remove(files: names(folder))
    }

    override func stop() {
        timer?.invalidate()
        timer = nil
        turn += 1
        saver.flush()
    }

    override func configChanged() {
        watch()
        if host.isOpen { lookAtKey() }
    }

    /// macOS doesn't say when something is copied; its counter is looked at
    /// instead, which costs next to nothing.
    private func watch() {
        let wanted = host.config.clipboard.enabled
        if wanted, timer == nil {
            lastCount = board.changeCount   // what is there already was not copied while Condu watched
            timer = Timer.main(0.7, repeats: true, tolerance: 0.3) { [weak self] _ in self?.look() }
        } else if !wanted, let t = timer {
            t.invalidate()
            timer = nil
            turn += 1
        }
    }

    /// Takes what is on the clipboard now, if it is new.
    func look() {
        // Not while the history is switched off.
        guard timer != nil, !making else { return }
        let count = board.changeCount
        guard count != lastCount else { return }
        let cfg = host.config.clipboard
        guard let c = board.read(pictures: cfg.maxImagesMB > 0) else {
            empty = (count, empty.count == count ? empty.looks + 1 : 1)
            if empty.looks > ClipboardPanel.looksAgain { lastCount = count }
            return
        }
        lastCount = count
        guard !c.transient else { return }
        // A private copy is kept, sealed, only as text: a picture or files would lie on the disk in the clear.
        if c.concealed, !cfg.keepPrivate || c.text == nil || !c.files.isEmpty { return }
        let item: ClipItem
        if !c.files.isEmpty {
            item = ClipItem(kind: .files, text: c.files.joined(separator: "\n"))
        } else if let text = c.text {
            let cut = String(text.prefix(ClipboardPanel.longestText))
            guard !cut.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            if c.concealed {
                guard let sealed = sealer.seal(cut) else { return }
                item = ClipItem(kind: .text, text: sealed, secret: true, mark: "secret:\(UUID().uuidString)")
            } else {
                item = ClipItem(kind: ClipItem.isLink(cut) ? .link : .text, text: ClipItem.isLink(cut) ? cut.trimmingCharacters(in: .whitespacesAndNewlines) : cut)
            }
        } else if cfg.maxImagesMB > 0, c.png != nil || c.tiff != nil {
            keepPicture(png: c.png, tiff: c.tiff)
            return
        } else {
            return
        }
        add(item, atMs: DateText.nowMs)
    }

    private func add(_ new: ClipItem, atMs: Int) {
        var item = new
        item.atMs = atMs
        let cfg = host.config.clipboard
        remove(files: store.add(item, maxItems: cfg.maxItems, maxImageBytes: cfg.maxImagesMB * 1024 * 1024))
        saver.schedule { [weak self] in self?.save() }
        if host.isOpen { host.redraw() }
    }

    /// A picture is turned into PNG, fingerprinted, measured and written in the background: that costs
    /// a good part of a second for a large one. Only then is it added, if it is still wanted.
    private func keepPicture(png: Data?, tiff: Data?) {
        making = true
        let tiff = tiff.map(Bytes.init)
        let at = DateText.nowMs, turn = self.turn
        let folder = self.folder, gate = host.gate, work = host.services.work
        work.run {
            let made = ClipboardPanel.makePicture(png: png, tiff: tiff, into: folder, gate: gate)
            // (Not weak: should the tab be switched off meanwhile, somebody still has to take the file away.)
            work.main {
                self.making = false
                let wanted = self.timer != nil && turn == self.turn && self.host.config.clipboard.maxImagesMB > 0
                guard let item = made else { return }
                if wanted { self.add(item, atMs: at) } else { self.remove(files: [item.file]) }
            }
        }
    }

    /// A picture's bytes on their way into the history: held by one hand only, which can let go of them for everybody.
    private final class Bytes {
        var data: Data?
        init(_ data: Data) { self.data = data }
    }

    /// The picture as a PNG file in `folder`, and the item for it; nil if it is no picture, too large, or not written.
    private static func makePicture(png: Data?, tiff: Bytes?, into folder: URL, gate: FileGate) -> ClipItem? {
        guard let data = png ?? tiff.flatMap({ pngFromTIFF($0, gate: gate) }), data.count <= MacPasteboard.biggestPicture,
              let size = CGImageSourceCreateWithData(data as CFData, nil).flatMap({ PictureTools.pixelSize($0) }) else { return nil }
        let name = KeychainSeal.fingerprint(data) + ".png"
        do { try gate.write(data, to: folder.appendingPathComponent(name)) } catch { return nil }
        return ClipItem(kind: .image, file: name, bytes: data.count, width: size.w, height: size.h, mark: "image:\(name)")
    }

    /// The TIFF as a PNG. Its bytes go into a file first and out of our hands: held while the picture was
    /// unpacked and packed anew, a 12-megapixel photo took Condu to 178 MB (docs/footprint.md).
    private static func pngFromTIFF(_ tiff: Bytes, gate: FileGate) -> Data? {
        guard let work = try? gate.workFolder() else { return nil }
        defer { try? gate.remove(work) }
        let file = work.appendingPathComponent("copied.tiff")
        guard put(tiff, into: file, gate: gate) else { return nil }
        return autoreleasepool {
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            return ConvertPictures.encode(image, as: "public.png")
        }
    }

    /// Writes the bytes to `file` and lets go of them. (A function of its own: nothing of them is held once it is back.)
    private static func put(_ bytes: Bytes, into file: URL, gate: FileGate) -> Bool {
        guard let data = bytes.data else { return false }
        bytes.data = nil
        return (try? gate.write(data, to: file)) != nil
    }

    private func remove(files: [String]) {
        let needed = store.files
        for f in files where !needed.contains(f) {
            try? host.gate.remove(folder.appendingPathComponent(f))
            thumbs[f] = nil
            asked.remove(f)
        }
    }

    /// Private copies are asked for, and macOS wants to ask before Condu may use the key that seals them.
    private var locked = false
    private var unlocking = false

    private func lookAtKey() {
        let cfg = host.config.clipboard
        locked = cfg.enabled && cfg.keepPrivate && sealer.asks
    }

    /// The user pressed the button, or a private copy: macOS may ask now. Its window waits, so in the background.
    private func unlock(_ then: @escaping (Bool) -> Void) {
        guard !unlocking else { return }
        unlocking = true
        let sealer = self.sealer
        let work = host.services.work
        work.run { [weak self] in
            let got = sealer.unlock()
            work.main {
                guard let self = self else { return }
                self.unlocking = false
                self.lookAtKey()
                then(got)
                self.host.redraw()
            }
        }
    }

    override func opened() {
        load()
        lookAtKey()
        look()
        query = ""
        scroll.jump(to: 0)
    }

    override func closed() {
        saver.flush()
        thumbs.removeAll()
        asked.removeAll()
        sitting += 1
    }

    // MARK: Drawing

    private func shown() -> [ClipItem] {
        let list = found ?? store.shown(tab, query: query)
        found = list
        return list
    }

    private func title(_ t: ClipStore.Tab) -> String {
        switch t {
        case .all: return tr("All")
        case .text: return tr("Text")
        case .links: return tr("Links")
        case .pictures: return tr("Pictures")
        case .files: return tr("Files")
        case .pinned: return tr("Pinned")
        }
    }

    override func draw(_ p: Painter, _ r: Rect) {
        load()
        guard host.config.clipboard.enabled else {
            p.ask("doc.on.clipboard", tr("Clipboard history is off"), tr("Nothing you copy is kept."),
                  button: tr("Turn it on"), Action("clip.enable"), in: r)
            return
        }
        let (head, body) = r.cutTop(26)
        // The chips keep their words in every language: the search field and
        // their padding give way first. "Pinned" is a pin, which needs no word.
        let tabs = ClipStore.Tab.allCases
        let words = tabs.map { $0 == .pinned ? 12.0 : p.measure(title($0), size: 11.5, weight: .medium).w }
        let text = words.reduce(0, +), n = Double(tabs.count)
        let searchW = clamp(head.w - 30 - text - n * 20 - (n - 1) * 4 - 8, 84, 130)
        let (tools, tabsArea) = head.cutRight(searchW + 30)
        let room = tabsArea.w - 6
        let gap = text + n * 20 + (n - 1) * 4 > room ? 2.0 : 4.0
        let pad = clamp((room - text - (n - 1) * gap) / n, 6, 20)
        var x = tabsArea.x
        for (i, t) in tabs.enumerated() {
            let chip = Rect(x: x, y: head.y + 1, w: words[i] + pad, h: 24)
            x += chip.w + gap
            guard chip.maxX <= tabsArea.maxX else { break }
            let on = t == tab
            p.fill(chip, on ? p.accent : p.veil(0.08), radius: 12)
            p.hit(chip, Action("clip.tab", t.rawValue), radius: 12)
            if t == .pinned {
                p.symbol(["pin.fill", "pin"], in: chip, size: 10, color: on ? p.onAccent : p.text)
            } else {
                p.text(title(t), in: chip, size: 11.5, weight: .medium, color: on ? p.onAccent : p.text, align: .centre)
            }
        }
        let (clearArea, searchArea) = tools.cutRight(26)
        p.card(searchArea.inset(dx: 0, dy: 1), radius: 9)
        p.field("clip.q", in: searchArea.inset(dx: 9, dy: 5), text: query, placeholder: tr("Search"), size: 11.5)
        p.iconButton("trash", in: clearArea.centred(w: 22, h: 22), Action("clip.clear"), size: 10.5, color: p.subtext,
                     enabled: store.items.contains { !$0.pinned })

        var list = body.cutTop(6).1
        if locked {
            let (strip, below) = list.cutTop(34)
            list = below.cutTop(6).1
            p.card(strip, radius: 10)
            let label = tr("Unlock…")
            let w = p.measure(label, size: 11, weight: .medium).w + 20
            let (right, left) = strip.inset(dx: 8, dy: 0).cutRight(w)
            p.button(label, in: right.centred(w: w, h: 22), Action("clip.unlock"), style: .accent, size: 11, enabled: !unlocking)
            let (sign, words) = left.cutRight(8).1.cutLeft(18)
            p.symbol("lock.fill", in: sign.centred(w: 12, h: 12), size: 10, color: Painter.orange)
            p.text(tr("Private copies aren't kept until macOS lets Condu use its key."), in: words, size: 10.5, color: p.subtext, lines: 2)
        }
        let shown = self.shown()
        guard !shown.isEmpty else {
            if store.items.isEmpty {
                p.empty("doc.on.clipboard", tr("Nothing copied yet"), tr("What you copy shows up here."), in: list)
            } else {
                p.empty("magnifyingglass", tr("Nothing found"), "", in: list)
            }
            return
        }
        let rowH = 44.0
        p.scroll(in: list, contentHeight: Double(shown.count) * rowH, &scroll) { offset in
            var y = list.y - offset
            for item in shown {
                let row = Rect(x: list.x, y: y, w: list.w - 5, h: rowH - 3)
                y += rowH
                guard row.maxY > list.y, row.y < list.maxY else { continue }
                drawRow(p, item, row)
            }
        }
    }

    /// The small picture of a file, made in the background and asked for once; the tab draws it when it is there.
    private func lookForThumb(_ item: ClipItem) {
        let file = item.file, side = ClipboardPanel.thumbSide(item.width, item.height)
        guard thumbs[file] == nil, asked.insert(file).inserted else { return }
        let url = folder.appendingPathComponent(file), sitting = self.sitting, work = host.services.work
        work.run {
            let small = PictureTools.small(url, side: side)
            work.main { [weak self] in
                guard let self = self, sitting == self.sitting, let cg = small else { return }
                self.thumbs[file] = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
                self.host.redraw()
            }
        }
    }

    private func drawRow(_ p: Painter, _ item: ClipItem, _ row: Rect) {
        let id = String(item.id)
        p.card(row, radius: 10)
        p.hit(row, Action("clip.copy", id), radius: 10, draggable: true)
        let (thumb, afterThumb) = row.inset(dx: 6, dy: 4).cutLeft(34)
        let box = thumb.centred(w: 32, h: 32)
        var main = "", sub = ""
        switch item.kind {
        case .image:
            lookForThumb(item)
            if let img = thumbs[item.file] { p.image(img, in: box, radius: 6) } else { p.symbol("photo", in: box, size: 16, color: p.subtext) }
            main = tr("Picture")
            sub = "\(item.width) × \(item.height)"
        case .link:
            p.fill(box, p.veil(0.08), radius: 8)
            p.symbol("link", in: box, size: 13, color: p.accent)
            main = item.text
            sub = URL(string: item.text)?.host ?? ""
        case .files:
            p.fill(box, p.veil(0.08), radius: 8)
            p.symbol(item.paths.count > 1 ? "doc.on.doc" : "doc", in: box, size: 13, color: p.subtext)
            let names = item.paths.map { ($0 as NSString).lastPathComponent }
            main = names.first ?? ""
            sub = names.count > 1 ? trf("and {} more", names.count - 1) : SearchRank.shortFolder((item.paths.first.map { ($0 as NSString).deletingLastPathComponent }) ?? "", home: NSHomeDirectory())
        case .text:
            p.fill(box, p.veil(0.08), radius: 8)
            p.symbol(item.secret ? "lock.fill" : "text.alignleft", in: box, size: 13, color: item.secret ? Painter.orange : p.subtext)
            // As much of it as a row can show: a long text isn't read through at every draw.
            main = item.secret ? "••••••••••" : item.text.drop { $0.isWhitespace }.prefix(1000).split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(3).joined(separator: " ⏎ ")
            sub = item.secret ? tr("Private") : ""
        }
        let (buttons, words) = afterThumb.cutRight(50)
        p.iconButton(item.pinned ? "pin.fill" : "pin", in: Rect(x: buttons.x + 2, y: buttons.midY - 11, w: 22, h: 22), Action("clip.pin", id),
                     size: 10, color: item.pinned ? p.accent : p.subtext.alpha(0.8))
        p.iconButton("xmark", in: Rect(x: buttons.x + 26, y: buttons.midY - 11, w: 22, h: 22), Action("clip.delete", id), size: 8.5,
                     color: p.subtext.alpha(0.8))
        let textArea = words.inset(dx: 8, dy: 1)
        let when = DateText.ago(item.atMs)
        if sub.isEmpty {
            let (a, b) = textArea.cutTop(textArea.h * 0.58)
            p.text(main, in: a, size: 12)
            p.text(when, in: b, size: 10, color: p.subtext)
        } else {
            let (a, b) = textArea.cutTop(textArea.h * 0.55)
            p.text(main, in: a, size: 12)
            p.text("\(sub) · \(when)", in: b, size: 10, color: p.subtext)
        }
    }

    // MARK: What happens

    private func content(_ item: ClipItem) -> PasteboardContent? {
        switch item.kind {
        case .text, .link:
            if item.secret {
                guard let plain = sealer.open(item.text) else { return nil }
                return PasteboardContent(text: plain, concealed: true)
            }
            return PasteboardContent(text: item.text)
        case .files:
            return PasteboardContent(files: item.paths)
        case .image:
            guard let data = try? Data(contentsOf: folder.appendingPathComponent(item.file)) else { return nil }
            return PasteboardContent(png: data)
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "clip.enable":
            host.setConfig(table: "clipboard", key: "enabled", value: "true")
        case "clip.tab":
            tab = ClipStore.Tab(rawValue: action.arg) ?? .all
            scroll.jump(to: 0)
        case "clip.pin":
            guard let id = Int(action.arg) else { return }
            store.togglePin(id)
            save()
        case "clip.delete":
            guard let id = Int(action.arg) else { return }
            if let file = store.remove(id) { remove(files: [file]) }
            save()
        case "clip.clear":
            remove(files: store.clear())
            save()
        case "clip.unlock":
            unlock { _ in }
        case "clip.copy":
            guard let id = Int(action.arg), let item = store.item(id) else { return }
            if item.secret, sealer.asks {
                unlock { [weak self] got in
                    guard let self = self else { return }
                    if got {
                        self.act(action)
                    } else {
                        self.host.show(Popup(kind: .message, symbols: ["lock.fill"], title: tr("The private copy stays sealed"),
                                             body: tr("macOS didn't let Condu use its key."), canWait: true, key: "clip.locked"))
                    }
                }
                return
            }
            guard let c = content(item) else { return }
            board.write(c)
            // A private one is not taken a second time; the others move to the top by being seen again.
            if item.secret { lastCount = board.changeCount } else { look() }
            host.collapse()
            host.show(Popup(kind: .word, symbols: ["checkmark.circle.fill", "checkmark"], title: tr("Copied"), key: "copied"))
            return
        default: return
        }
        host.redraw()
    }

    override func fieldChanged(_ id: String, _ text: String) {
        guard id == "clip.q" else { return }
        query = text
        scroll.jump(to: 0)
    }

    override func dragItems(_ action: Action) -> [NSPasteboardWriting] {
        guard action.id == "clip.copy", let id = Int(action.arg), let item = store.item(id) else { return [] }
        switch item.kind {
        case .text: return item.secret ? [] : [item.text as NSString]
        case .link: return [URL(string: item.text).map { $0 as NSURL } ?? item.text as NSString]
        case .files: return item.paths.map { URL(fileURLWithPath: $0) as NSURL }
        case .image: return [folder.appendingPathComponent(item.file) as NSURL]
        }
    }

    override func debugState() -> [String: Any] {
        load()
        var kinds: [String: Int] = [:]
        for i in store.items { kinds[i.kind.rawValue, default: 0] += 1 }
        return ["count": store.items.count, "kinds": kinds, "pinned": store.items.filter(\.pinned).count,
                "secret": store.items.filter(\.secret).count, "watching": timer != nil, "locked": locked,
                "shown": shown().count, "thumbs": thumbs.count]
    }
}

public extension DateText {
    /// How long ago, short: "now", "5 min", "2 h", "3 d".
    static func ago(_ ms: Int) -> String {
        let s = max(0, (nowMs - ms) / 1000)
        if s < 60 { return tr("now") }
        if s < 3600 { return "\(s / 60) \(tr("min"))" }
        if s < 86_400 { return "\(s / 3600) \(tr("h"))" }
        return "\(s / 86_400) \(tr("d"))"
    }

    /// "120 GB", as the Finder writes sizes.
    static func bytes(_ n: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        return f.string(fromByteCount: n)
    }
}
