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
            self?.own(note.userInfo?["title"] as? String ?? "", note.userInfo?["body"] as? String ?? "", counted: note.userInfo?["counted"] as? Bool ?? false)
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
    private func own(_ title: String, _ body: String, counted: Bool) {
        guard !title.isEmpty else { return }
        store.upsert(Notice(id: nextOwn, appID: FileGate.bundleID, app: "Condu", title: title, body: body, at: Now.date.timeIntervalSince1970))
        let before = badge
        if !counted { noteFresh([nextOwn]) }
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
        // One app's stand together, the app with the newest first.
        let notices = store.grouped().flatMap(\.items)
        guard !notices.isEmpty else {
            drawNothing(p, r)
            return
        }
        let wide = r.w >= 560
        let (side, rest) = r.cutLeft(wide ? 160 : 118)
        drawStanding(p, side, count: notices.count)
        let list = rest.cutLeft(wide ? 24 : 10).1, rowH = 51.0
        p.scroll(in: list, contentHeight: Double(notices.count) * rowH, &scroll) { offset in
            for (i, n) in notices.enumerated() {
                let row = Rect(x: list.x, y: list.y + Double(i) * rowH - offset, w: list.w - 5, h: rowH - 1)
                if row.maxY > list.y, row.y < list.maxY { drawItem(p, row, n) }
            }
        }
    }

    /// How many there are, why the Mac's own are missing, and the button that clears them.
    private func drawStanding(_ p: Painter, _ r: Rect, count: Int) {
        let h = p.figure(String(count), in: Rect(x: r.x, y: r.y + 4, w: r.w, h: 64), size: 84) + 12
        let (foot, top) = r.cutBottom(28)
        p.text(tr("Notifications"), in: top.cutTop(h).1.cutTop(20).0, size: 14, weight: .semibold)
        if let words = problemWords {
            p.text(words.title, in: top.cutTop(h + 22).1.cutBottom(4).1, size: 11, color: Painter.orange, lines: 5, top: true)
        }
        let asked = clearAsked, label = asked ? tr("Clear all?") : tr("Clear all")
        // (The question is the longer one: without the sign it has room.)
        let extra = asked ? 24.0 : 42, size = p.size(of: label, upTo: 12, in: r.w - extra)
        let pill = foot.cutLeft(min(r.w, p.measure(label, size: size, weight: .medium).w + extra)).0
        p.button(label, in: pill, Action("notice.clear"), style: asked ? .accent : .soft, symbol: asked ? nil : "checkmark", size: size)
    }

    private func drawItem(_ p: Painter, _ r: Rect, _ n: Notice) {
        let over = Action("notice.row", String(n.id)), close = Action("notice.close", String(n.id)), mute = Action("notice.mute", n.app)
        p.hit(r, over, radius: 16)
        let (iconR, rest) = r.inset(dx: 9, dy: 0).cutLeft(30)
        let spot = iconR.centred(w: 30, h: 30)
        if let image = icon(n) { p.image(image, in: spot, fit: true) } else {
            p.symbol(n.id < 0 ? ["bell.badge.fill", "bell.fill"] : ["app.badge.fill", "app.fill", "app"], in: spot, size: 18, color: n.id < 0 ? p.accent : p.subtext)
        }
        // What closes it and what mutes its app show while the pointer is on it; a muted one always says so.
        let (buttons, words) = rest.cutLeft(11).1.cutRight(46)
        let muted = Notices.isMuted(n.app, host.config.notifications.mute)
        let (closeR, muteR) = (buttons.cutRight(22).0.centred(w: 22, h: 22), buttons.cutLeft(22).0.centred(w: 22, h: 22))
        p.hit(closeR, close, radius: 11)
        // Condu's own are not from an app to mute.
        if n.id >= 0 { p.hit(muteR, mute, radius: 11) }
        let here = p.hovered == over || p.hovered == close || (p.hovered == mute && n.id >= 0)
        if here { p.symbol("xmark", in: closeR, size: 9, color: p.subtext, weight: .medium) }
        if n.id >= 0, here || muted {
            p.symbol(muted ? ["bell.slash.fill", "bell.slash"] : ["bell"], in: muteR, size: 11, color: muted ? Painter.orange : p.subtext, weight: .medium)
        }

        let body = n.body.replacingOccurrences(of: "\n", with: " ")
        let bodyH = body.isEmpty ? 0 : p.measure(body, size: 11.5, width: words.w, lines: 2).h
        let (top, below) = Rect(x: words.x, y: r.midY - (17 + bodyH) / 2, w: words.w, h: 17 + bodyH).cutTop(17)
        let ago = DateText.ago(Int(n.at * 1000)), agoW = p.measure(ago, size: 11, digits: true).w + 4
        p.text(ago, in: top.cutRight(agoW).0, size: 11, color: p.subtext, align: .right, digits: true)
        p.text(n.title.isEmpty ? n.app : n.title, in: top.cutRight(agoW + 4).1, size: 13, weight: .semibold)
        p.text(body, in: below, size: 11.5, color: p.subtext, lines: 2, top: true)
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
            // Off until asked for: reading the centre touches a file macOS guards.
            p.quiet(tr("Show your Mac's notifications here?"),
                    tr("Condu reads Notification Centre and changes nothing in it. It needs Full Disk Access, which you give in System Settings."),
                    [(tr("Switch on"), Action("notice.enable"))], style: .accent, in: r)
            return
        }
        guard let words = problemWords else {
            p.quiet(tr("You're all caught up"), tr("New notifications from your apps show up here"), in: r)
            return
        }
        p.quiet(words.title, words.body, problem == .needsAccess ? [(tr("Open System Settings…"), Action("notice.settings"))] : [], style: .accent, in: r)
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
