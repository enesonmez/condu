// The Notifications tab: what Notification Centre holds, grouped by app,
// and what Condu itself said (a reminder, a timer that ended). Read only:
// closing one here takes it off this list, not out of the centre.
//
// Reading the centre needs Full Disk Access, which only the user can give;
// until then the tab shows Condu's own and says how to allow the rest.
// Nothing of a notification is written to the log; to disk goes only which
// of the centre's were closed here (its number and when it came), so that they
// stay closed after a restart.

import AppKit
import ConduCore

final class NotificationsPanel: Panel {
    private var store = NoticeStore()
    private var problem: NoticeProblem?
    /// The first look is in: what comes later is news.
    private var primed = false
    private var reading = false
    private var again = false
    private var open = false
    private var nextOwn = -1
    private var clearArmed: Int?
    /// The setting the centre is read by now; a change of any other setting leaves it alone.
    private var followed = false
    /// By app; one that has no picture is remembered too, so it isn't looked for at every draw.
    private var icons: [String: NSImage?] = [:]
    private var observers: [NSObjectProtocol] = []
    let settle = Debounce(Notices.settle)
    private var source: NoticeSource { host.services.notices }
    private var kept: Kept<[Int: Double]> { Kept("notices-closed.json", gate: host.gate) }
    /// What the file holds, so that it is written only when that changes.
    private var keptClosed: [Int: Double] = [:]

    init(host: PanelHost) {
        super.init(id: .notifications, host: host)
    }

    private var system: Bool { host.config.notifications.system }

    // MARK: Listening, with the island closed too

    override func start() {
        // Condu's own are numbered anew at every start: only the centre's are kept.
        keptClosed = kept.load([:]).filter { $0.key >= 0 }
        store = NoticeStore(closed: keptClosed)
        observers = [NotificationCenter.default.addObserver(forName: IslandController.said, object: nil, queue: .main) { [weak self] note in
            self?.own(note.userInfo?["title"] as? String ?? "", note.userInfo?["body"] as? String ?? "")
        }]
        follow()
    }

    override func stop() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        source.unwatch()
        settle.cancel()
    }

    /// Follows the setting: the centre is read only while "show the Mac's notifications" is on.
    private func follow() {
        followed = system
        if system {
            listen()
            read()
        } else {
            source.unwatch()
            settle.cancel()
            problem = nil
            primed = false
            store.dropCentre()
        }
    }

    /// Whether Notification Centre can be read (Full Disk Access). Known only from reading it, which is not done just to know.
    var access: Permission {
        guard system, primed || problem != nil else { return .unknown }
        return problem == .needsAccess ? .refused : .allowed
    }

    private func listen() {
        source.watch { [weak self] in
            guard let self = self else { return }
            self.settle.schedule { [weak self] in self?.read() }
        }
    }

    override func configChanged() {
        if system != followed { follow() }
        host.redraw()
    }

    private func read() {
        guard system else { return }
        guard !reading else {
            again = true
            return
        }
        reading = true
        let source = self.source, work = host.services.work
        work.run { [weak self] in
            let answer = source.read()
            work.main {
                guard let self = self else { return }
                self.reading = false
                self.take(answer)
                if self.again {
                    self.again = false
                    self.read()
                }
            }
        }
    }

    private func take(_ answer: Result<[Notice], NoticeProblem>) {
        guard system else { return }
        let before = badge
        defer { if badge != before { host.liveChanged() } }
        switch answer {
        case .failure(let why):
            problem = why
            store.dropCentre()
            // What is there once it can be read again is no news.
            primed = false
        case .success(let list):
            // Readable now and not before (access was given meanwhile): its changes are listened to from here on.
            if problem != nil { listen() }
            problem = nil
            let fresh = store.sync(list)
            let news = Notices.popups(fresh, muted: host.config.notifications.mute, primed: primed)
            primed = true
            noteFresh(news.map { $0.id })
            keep()
            if host.config.popups.notifications {
                // The newest of them, in words; never more than one popup for a burst.
                if let n = news.max(by: { $0.at < $1.at }) {
                    host.show(Popup(kind: .message, symbols: ["bell.fill", "bell"], title: n.title.isEmpty ? n.app : "\(n.app): \(n.title)",
                                    body: n.body.replacingOccurrences(of: "\n", with: " "), action: Action("tab", PanelID.notifications.rawValue),
                                    key: "notice"))
                }
            }
        }
        if open { host.redraw() }
    }

    /// Something Condu itself said.
    private func own(_ title: String, _ body: String) {
        guard !title.isEmpty else { return }
        store.upsert(Notice(id: nextOwn, appID: FileGate.bundleID, app: "Condu", title: title, body: body, at: Now.date.timeIntervalSince1970))
        let before = badge
        noteFresh([nextOwn])
        nextOwn -= 1
        if badge != before { host.liveChanged() }
        if open { host.redraw() }
    }

    /// New ones are counted until the tab is looked at; while it is open they are seen.
    private func noteFresh(_ ids: [Int]) {
        if !open { store.markUnseen(ids) }
    }

    /// Writes which of the centre's were closed, when that changed.
    private func keep() {
        let now = store.closed.filter { $0.key >= 0 }
        guard now != keptClosed else { return }
        keptClosed = now
        kept.save(now)
    }

    override var badge: Int { min(store.unseen.count, Notices.badgeMost) }

    // MARK: The tab

    override func opened() {
        open = true
        if !store.unseen.isEmpty {
            store.seeAll()
            host.liveChanged()
        }
        clearArmed = nil
        scroll.jump(to: 0)
        // Looked at again when opened: the file may have changed without a word.
        read()
    }

    override func closed() {
        open = false
        clearArmed = nil
        icons = [:]
    }

    private var clearAsked: Bool {
        clearArmed.map { nowMs - $0 < Notices.clearConfirmMs } ?? false
    }

    override func draw(_ p: Painter, _ r: Rect) {
        if !clearAsked { clearArmed = nil }
        let (head, body) = r.cutTop(24)
        let groups = store.grouped()
        drawHead(p, head, count: store.items.count)
        let list = body.cutTop(6).1
        if groups.isEmpty {
            drawNothing(p, list)
            return
        }
        // Why the Mac's own are missing, above Condu's.
        var rows = list
        if let words = problemWords {
            let (note, rest) = list.cutTop(22)
            p.text(words.title, in: note.inset(dx: 4, dy: 0), size: 10.5, color: Painter.orange)
            rows = rest
        }
        let groupH = 22.0, itemH = 54.0, gap = 6.0
        let height = groups.reduce(0.0) { $0 + groupH + Double($1.items.count) * (itemH + gap) }
        p.scroll(in: rows, contentHeight: height, &scroll) { offset in
            var y = rows.y - offset
            for g in groups {
                let headR = Rect(x: rows.x, y: y, w: rows.w - 6, h: groupH)
                y += groupH
                if headR.maxY > rows.y, headR.y < rows.maxY { drawGroup(p, headR, g.app, g.items.count) }
                for n in g.items {
                    let card = Rect(x: rows.x, y: y, w: rows.w - 6, h: itemH)
                    y += itemH + gap
                    if card.maxY > rows.y, card.y < rows.maxY { drawItem(p, card, n) }
                }
            }
        }
    }

    private func drawHead(_ p: Painter, _ r: Rect, count: Int) {
        p.text(tr("Notifications"), in: r.inset(dx: 2, dy: 0), size: 13.5, weight: .semibold)
        guard count > 0 else { return }
        let asked = clearAsked
        let label = asked ? tr("Clear all?") : tr("Clear all")
        let w = max(asked ? 84 : 72, p.measure(label, size: 11, weight: .semibold).w + 20)
        let pill = Rect(x: r.maxX - w, y: r.y + 1, w: w, h: r.h - 2)
        p.fill(pill, asked ? Painter.red.alpha(0.2) : p.veil(0.08), radius: pill.h / 2)
        p.hit(pill, Action("notice.clear"), radius: pill.h / 2)
        p.text(label, in: pill, size: 11, weight: .semibold, color: asked ? Painter.red : p.subtext, align: .centre)
    }

    private func drawGroup(_ p: Painter, _ r: Rect, _ app: String, _ count: Int) {
        let muted = Notices.isMuted(app, host.config.notifications.mute)
        let (bell, name) = r.cutRight(24)
        p.text(count > 1 ? "\(app.uppercased())  ·  \(count)" : app.uppercased(), in: name.inset(dx: 4, dy: 0), size: 10, weight: .semibold, color: p.subtext)
        // Condu's own are not from an app to mute.
        if app != "Condu" {
            p.iconButton(muted ? ["bell.slash.fill", "bell.slash"] : ["bell"], in: bell.centred(w: 20, h: 20), Action("notice.mute", app), size: 9.5,
                         color: muted ? Painter.orange : p.subtext.alpha(0.8))
        }
    }

    private func drawItem(_ p: Painter, _ r: Rect, _ n: Notice) {
        p.card(r, radius: 10)
        let inner = r.inset(dx: 9, dy: 7)
        let (iconR, rest) = inner.cutLeft(28)
        let spot = iconR.cutTop(28).0
        if let image = icon(n) { p.image(image, in: spot, fit: true) } else {
            p.symbol(n.id < 0 ? ["bell.badge.fill", "bell.fill"] : ["app.badge.fill", "app.fill", "app"], in: spot, size: 16, color: n.id < 0 ? p.accent : p.subtext)
        }
        let words = rest.cutLeft(9).1
        let (close, text) = words.cutRight(20)
        p.iconButton("xmark", in: close.cutTop(20).0, Action("notice.close", String(n.id)), size: 8, color: p.subtext.alpha(0.8))
        let (top, below) = text.cutTop(16)
        let ago = DateText.ago(Int(n.at * 1000))
        let agoW = p.measure(ago, size: 10, digits: true).w + 4
        p.text(ago, in: top.cutRight(agoW).0, size: 10, color: p.subtext, align: .right, digits: true)
        p.text(n.title.isEmpty ? n.app : n.title, in: top.cutRight(agoW + 4).1, size: 12, weight: .semibold)
        p.text(n.body.replacingOccurrences(of: "\n", with: " "), in: below.cutRight(2).1, size: 11, color: p.text.alpha(0.8), lines: 2, top: true)
    }

    private var problemWords: (title: String, body: String)? {
        guard system else { return nil }
        switch problem {
        case .needsAccess?:
            return (tr("Your Mac's notifications need Full Disk Access"), tr("Allow Condu in System Settings, Privacy & Security. It only reads."))
        case .unreadable?:
            return (tr("This macOS keeps its notifications in a way Condu can't read"), tr("What Condu itself says still shows here."))
        case nil: return nil
        }
    }

    /// Nothing to list: all caught up, or why the Mac's own can't be shown.
    private func drawNothing(_ p: Painter, _ r: Rect) {
        if !system {
            // Off until asked for: reading the centre is what makes macOS ask for access.
            p.ask("bell", tr("Show your Mac's notifications here?"),
                  tr("Condu reads Notification Centre and changes nothing in it. It needs Full Disk Access, which you give in System Settings."),
                  button: tr("Switch on"), Action("notice.enable"), in: r)
            return
        }
        guard let words = problemWords else {
            p.empty("bell", tr("You're all caught up"), tr("New notifications from your apps show up here"), in: r)
            return
        }
        if problem == .needsAccess {
            p.ask("lock", words.title, words.body, button: tr("Open System Settings…"), Action("notice.settings"), in: r)
        } else {
            p.empty("questionmark.circle", words.title, words.body, in: r)
        }
    }

    private func icon(_ n: Notice) -> NSImage? {
        guard n.id >= 0 else { return nil }
        if let have = icons[n.appID] { return have }
        guard icons.count < 100 else { return nil }
        let files = host.services.files
        let image = source.appPath(n.appID).flatMap { files.exists($0) ? files.icon($0) : nil }
        icons[n.appID] = .some(image)
        return image
    }

    // MARK: What happens

    override func act(_ action: Action) {
        switch action.id {
        case "notice.close":
            guard let id = Int(action.arg) else { return }
            store.close(id)
            keep()
        case "notice.clear":
            if clearAsked {
                clearArmed = nil
                store.closeAll()
                keep()
                scroll.jump(to: 0)
            } else {
                clearArmed = nowMs
                redraw(after: Notices.clearConfirmMs)
            }
        case "notice.mute":
            let muted = host.config.notifications.mute
            let next = Notices.isMuted(action.arg, muted) ? muted.filter { $0.caseInsensitiveCompare(action.arg) != .orderedSame } : Notices.muted(muted, with: action.arg)
            host.setConfig(table: "notifications", key: "mute", value: ConfigEdit.literal(next))
        case "notice.enable":
            host.setConfig(table: "notifications", key: "system", value: ConfigEdit.literal(true))
            configChanged()
        case "notice.settings":
            if let url = URL(string: SystemSettings.Page.fullDiskAccess.rawValue) { host.open(url) }
            return
        default: return
        }
        host.redraw()
    }

    override func debugState() -> [String: Any] {
        var out: [String: Any] = ["count": store.items.count, "groups": store.grouped().count, "unread": store.unseen.count, "kept": keptClosed.count, "system": system, "primed": primed,
                                  "clearAsked": clearAsked, "own": store.items.filter { $0.id < 0 }.count]
        switch problem {
        case .needsAccess?: out["problem"] = "needsAccess"
        case .unreadable?: out["problem"] = "unreadable"
        case nil: break
        }
        return out
    }
}
