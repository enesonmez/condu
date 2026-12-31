// The Wallpapers tab: the sections, and under them the section's pictures for
// today, the one under the pointer (or on the desktop) large at the left. A click puts one on the desktop; the user's own
// wallpaper stays one click away as the card "Yours". The round arrow at the
// right makes the section on view give a new picture every day.
//
// Nothing is asked of the internet before the tab is opened for the first
// time (or "a new wallpaper every day" is switched on).

import AppKit
import ConduCore

final class WallpapersPanel: Panel {
    /// What the tab knows of one section.
    private struct Shelf {
        var pictures: [WallPicture] = []
        var looking = false
        /// When (and on which day) it was last looked up, and whether that worked.
        var looked: (at: Int, day: Int, ok: Bool)?
    }

    private var shelves: [WallSection: Shelf] = [:]
    /// The section on view.
    private var section = WallSection.calm
    /// Chosen by a click, so opening the tab keeps to it.
    private var sectionPicked = false
    private var cards: [WallPick: NSImage] = [:]
    private var current: WallPick?
    /// The one the pointer was on last: it stays large while the pointer crosses the gap to the next.
    private var pointed: WallPick?
    /// How large the sections' names can be and how wide they are then: measured once for a language and a width, not at every draw.
    private var measured: (titles: [String], room: Double, size: Double, widths: [Double])?
    private var changes = WallChanges()
    /// How much of the picture on its way is here; nil while that isn't known.
    private var got: Double?
    private var trouble: String?
    /// The user's own wallpaper is one Condu can't put back, and until when a second click changes it all the same (ms).
    private var moving = false
    private var warned: Int?
    /// A word about what a click did, and until when it shows (ms).
    private var note: (words: String, until: Int)?
    /// The picture of the day: when it was last seen to, and for what.
    private var dailyAt: (at: Int, day: Int, section: WallSection, ok: Bool)?
    private var dailyRunning = false
    /// Something was to be seen to while it ran.
    private var dailyAgain = false
    private var open = false
    private var hourly: Timer?
    private var observers: [NSObjectProtocol] = []
    /// macOS tells several times of one screen that comes: looked at once that is over.
    let screensSettle = Debounce(2)
    private lazy var jobs = WallpaperJobs(host: host, wanted: { [weak self] in self?.observers.isEmpty == false ? self?.daily : nil },
                                          news: { [weak self] in self?.news($0) })

    init(host: PanelHost) {
        super.init(id: .wallpapers, host: host)
    }

    private var today: Int { WallClock.today().number }

    /// The section a new picture comes from every day, if that is on.
    private var daily: WallSection? {
        host.config.wallpapers.daily ? WallSection(rawValue: host.config.wallpapers.section) ?? .calm : nil
    }

    // MARK: A new picture every day, with the island closed too

    override func start() {
        let look: (Notification) -> Void = { [weak self] _ in self?.seeToDaily() }
        observers = [
            NotificationCenter.default.addObserver(forName: ControlServer.clockMoved, object: nil, queue: .main, using: look),
            NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main, using: look),
            // (Also when an app leaves full screen: one that waited for that goes up then.)
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil,
                                                              queue: .main, using: look),
        ]
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil,
                                                                queue: .main) { [weak self] _ in
            self?.screensSettle.schedule { self?.seeToScreens() }
        })
        pace()
        seeToDaily()
    }

    override func stop() {
        screensSettle.cancel()
        hourly?.invalidate()
        hourly = nil
        observers.forEach {
            NotificationCenter.default.removeObserver($0)
            NSWorkspace.shared.notificationCenter.removeObserver($0)
        }
        observers = []
        jobs.stop()
    }

    /// A look every hour while a picture of the day is wanted; none otherwise.
    private func pace() {
        if daily != nil, hourly == nil {
            hourly = Timer.main(3600, repeats: true, tolerance: 300) { [weak self] _ in self?.seeToDaily() }
        } else if daily == nil, let t = hourly {
            t.invalidate()
            hourly = nil
        }
    }

    private func seeToDaily() {
        guard let section = daily, WallDesk.dailyDue(dailyAt, now: nowMs, today: today, section: section), dailyFree() else { return }
        dailyAt = (nowMs, today, section, true)
        jobs.daily(section)
    }

    private func seeToScreens() {
        guard daily != nil, dailyFree() else { return }
        jobs.screensChanged()
    }

    /// Whether another run may start now; if not, it is seen to again once this one is over.
    private func dailyFree() -> Bool {
        dailyAgain = dailyRunning
        dailyRunning = true
        return !dailyAgain
    }

    override func configChanged() {
        pace()
        seeToDaily()
    }

    // MARK: The tab

    override func opened() {
        open = true
        if !sectionPicked { section = WallSection(rawValue: host.config.wallpapers.section) ?? .calm }
        trouble = nil
        note = nil
        scroll.jump(to: 0)
        look()
    }

    override func closed() {
        // The cards are read again when next opened.
        open = false
        cards = [:]
        pointed = nil
    }

    private func look() {
        var shelf = shelves[section] ?? Shelf()
        let refresh = !shelf.looking && WallDesk.stale(shelf.looked, now: nowMs, today: today)
        shelf.looking = shelf.looking || refresh
        shelves[section] = shelf
        jobs.look(section, refresh: refresh)
    }

    private func news(_ n: WallNews) {
        switch n {
        case .pictures(let s, let p): shelves[s, default: Shelf()].pictures = p
        case .current(let c): current = c
        case .moving(let m):
            moving = m
            if m { cards[.yours] = nil }
        case .card(let pick, let image):
            // (One of the section before may still be on its way.)
            guard open, pick == .yours || shelves[section]?.pictures.contains(where: { .picture($0.id) == pick }) == true else { return }
            cards[pick] = image
        case .pickAgain(let screen):
            if let url = URL(string: SystemSettings.Page.wallpaper.rawValue) { host.open(url) }
            host.collapse()
            host.show(Popup(kind: .message, symbols: ["photo"], title: screen.map { trf("Choose the wallpaper of {}", $0) } ?? tr("Choose your wallpaper again"),
                            body: tr("macOS doesn't tell which moving one it was."), canWait: true))
        case .looked(let s, let why):
            shelves[s, default: Shelf()].looking = false
            shelves[s, default: Shelf()].looked = (nowMs, today, why == nil)
            if s == section { trouble = why }
        case .unfinished(let s):
            shelves[s, default: Shelf()].looking = false
            if s == section, open { look() }
        case .got(let part): got = part
        case .changed(let why):
            trouble = why
            got = nil
            if let next = changes.done() { jobs.choose(next) }
        case .daily(let why):
            dailyRunning = false
            if why == WallpaperJobs.later || why == WallpaperJobs.unwanted {
                dailyAt = nil
            } else if let why = why {
                // Looked for again with a look that comes a while later.
                dailyAt?.ok = false
                trouble = why
            }
            // (Not in full screen: its end is a change of the Space, which looks again. Nor once the tab is off.)
            let again = dailyAgain && why != WallpaperJobs.later && !observers.isEmpty
            dailyAgain = false
            if again {
                seeToDaily()
                seeToScreens()
            }
        }
        host.redraw()
    }

    // MARK: Drawing

    override func draw(_ p: Painter, _ r: Rect) {
        let (head, afterHead) = r.cutTop(26)
        drawHead(p, head)
        if let got = got { p.edge(got) }
        let strip = afterHead.cutTop(10).1
        let shelf = shelves[section] ?? Shelf()
        if shelf.pictures.isEmpty {
            drawEmpty(p, strip, looking: shelves[section] == nil || shelf.looking)
        } else {
            drawCards(p, strip, WallDesk.cards(shelf.pictures))
        }
        // (With no pictures it stands in their place.)
        var said = shelf.pictures.isEmpty ? nil : trouble.map { tr($0) }
        if said == nil, let n = note {
            if n.until > nowMs {
                said = n.words
            } else {
                note = nil
            }
        }
        if let words = said { drawNote(p, strip, words, bad: trouble != nil) }
    }

    /// The chips on the left, the section's "every day" switch on the right.
    private func drawHead(_ p: Painter, _ r: Rect) {
        let (toggle, names) = r.cutRight(38)
        let on = daily == section
        let spot = Rect(x: toggle.maxX - 26, y: r.midY - 13, w: 26, h: 26)
        p.fill(spot, on ? p.accent : p.veil(0.10), radius: 13)
        p.hit(spot, Action("wall.daily"), radius: 13)
        p.says(tr("A new picture every day"), Action("wall.daily"), spot)
        p.symbol(["clock.arrow.circlepath", "arrow.clockwise"], in: spot, size: 12.5, color: on ? p.onAccent : p.text, weight: .medium)

        // Spread over the line; smaller where they would touch.
        let all = WallSection.allCases, titles = all.map { tr($0.title) }, n = Double(all.count)
        if measured?.titles != titles || measured?.room != names.w {
            func widths(_ size: Double) -> [Double] { titles.map { p.measure($0, size: size, weight: .semibold).w } }
            let size = stride(from: 13, to: 8, by: -0.5).first { widths($0).reduce(0, +) + (n - 1) * 8 <= names.w } ?? 8
            measured = (titles, names.w, size, widths(size))
        }
        guard let (_, _, size, wide) = measured else { return }
        let gap = min(22, (names.w - wide.reduce(0, +)) / (n - 1))
        var x = names.x
        for (i, s) in all.enumerated() {
            let name = Rect(x: x, y: r.y, w: wide[i], h: r.h), here = s == section
            p.hit(name.inset(dx: -min(8, gap / 2), dy: 1), Action("wall.section", s.rawValue), radius: 12)
            p.text(titles[i], in: name.inset(dx: -1, dy: 0), size: size, weight: here ? .semibold : .medium, color: here ? p.accent : p.subtext, align: .centre)
            // A dot on the section a new picture comes from every day.
            if daily == s { p.circle(name.maxX + 3, r.y + 6, 2, p.accent) }
            x += wide[i] + gap
        }
    }

    private func drawCards(_ p: Painter, _ r: Rect, _ picks: [WallPick]) {
        let wide = r.w >= 560
        let (large, rest) = r.cutLeft(wide ? 262 : 200)
        let grid = rest.cutLeft(12).1
        // The one the pointer is or was on, else the one on its way or on the desktop, else today's.
        if let here = picks.first(where: { p.hovered == Action("wall.pick", $0.name) }) { pointed = here }
        drawLarge(p, large, picks.first { pointed == $0 } ?? picks.first { changes.marked == $0 } ?? picks.first { current == $0 } ?? picks[0])
        let cols = wide ? 3 : 2, gap = 8.0
        let w = ((grid.w - 6 - gap * Double(cols - 1)) / Double(cols)).rounded(.down), h = ((r.h - gap) / 2).rounded(.down)
        let rows = (picks.count + cols - 1) / cols
        p.scroll(in: grid, contentHeight: Double(rows) * (h + gap) - gap, &scroll) { offset in
            for (i, pick) in picks.enumerated() {
                let card = Rect(x: grid.x + Double(i % cols) * (w + gap), y: grid.y - offset + Double(i / cols) * (h + gap), w: w, h: h)
                guard card.maxY > grid.y, card.y < grid.maxY else { continue }
                drawCard(p, card, pick, todays: i == 0)
            }
        }
    }

    /// One picture large, with its name and what a click does.
    private func drawLarge(_ p: Painter, _ r: Rect, _ pick: WallPick) {
        let action = Action("wall.pick", pick.name), foot = r.cutBottom(42).0
        p.hit(r, action, radius: 20)
        p.clip(r, radius: 20) {
            p.fill(r, p.veil(0.09))
            if let image = cards[pick] { p.image(image, in: r) } else {
                p.symbol(pick == .yours ? ["person.crop.rectangle", "photo"] : ["photo"], in: r.cutBottom(42).1, size: 26, color: p.subtext)
            }
            p.fill(foot, RGBA(0x06, 0x14, 0x1A, 0xB8))
        }
        let inner = foot.cutLeft(14).1.cutRight(8).1
        guard changes.marked != pick else {
            var words = inner
            // (Not that of the one before, when another was clicked meanwhile.)
            if let got = got, changes.running == pick {
                let (percent, left) = inner.cutRight(46)
                p.text("\(Int((got * 100).rounded()))%", in: percent.cutRight(6).1, size: 12.5, weight: .bold,
                       color: p.theme.isLight ? .white : p.accent, align: .right, digits: true)
                words = left
            }
            p.text(tr("Changing…"), in: words, size: 12.5, weight: .semibold, color: .white)
            return
        }
        let title = shelves[section]?.pictures.first { .picture($0.id) == pick }?.title ?? ""
        var words = inner
        if current == pick {
            let (mark, left) = inner.cutRight(28)
            p.symbol("checkmark", in: mark, size: 13, color: .white, weight: .bold)
            words = left
        } else {
            let label = tr("Use it"), (button, left) = inner.cutRight(p.measure(label, size: 12, weight: .medium).w + 28)
            p.button(label, in: button.inset(dx: 0, dy: 8), action, style: .accent)
            words = left.cutRight(8).1
        }
        p.text(pick == .yours ? tr("Yours") : title.isEmpty ? tr(section.title) : title, in: words, size: 12.5, weight: .semibold, color: .white)
    }

    private func drawCard(_ p: Painter, _ r: Rect, _ pick: WallPick, todays: Bool) {
        let radius = 14.0, ring = 2.5
        let on = current == pick
        p.hit(r, Action("wall.pick", pick.name), radius: radius)
        if on { p.fill(r, p.accent, radius: radius) }
        let inner = on ? r.inset(ring) : r
        let innerRadius = on ? radius - ring : radius
        if let image = cards[pick] {
            p.image(image, in: inner, radius: innerRadius)
        } else {
            // (Or the ring's colour would fill the card.)
            if on { p.fill(inner, p.theme.tint.alpha(1), radius: innerRadius) }
            p.fill(inner, p.veil(0.09), radius: innerRadius)
            p.symbol(pick == .yours ? ["person.crop.rectangle", "photo"] : ["photo"], in: inner, size: 16, color: p.subtext)
        }
        if p.hovered == Action("wall.pick", pick.name), changes.marked != pick { p.fill(inner, RGBA(0xFF, 0xFF, 0xFF, 0x1E), radius: innerRadius) }
        let shade = RGBA(0, 0, 0, 0x8C)
        var name: String?
        if pick == .yours { name = tr("Yours") } else if todays { name = tr("Today's") }
        if let name = name {
            let w = min(r.w - 14, p.measure(name, size: 10.5, weight: .semibold).w + 14)
            let tag = Rect(x: r.x + 7, y: r.maxY - 25, w: w, h: 18)
            p.fill(tag, shade, radius: 9)
            p.text(name, in: tag, size: 10.5, weight: .semibold, color: .white, align: .centre)
        }
        if on {
            let c = Rect(x: r.maxX - 25, y: r.y + 7, w: 18, h: 18)
            p.fill(c, shade, radius: 9)
            p.symbol("checkmark", in: c, size: 9, color: .white, weight: .bold)
        }
        if changes.marked == pick {
            p.fill(r, shade, radius: radius)
            p.text(tr("Changing…"), in: r.inset(dx: 6, dy: 0), size: 12, weight: .semibold, color: .white, align: .centre)
        }
    }

    /// Nothing to show yet.
    private func drawEmpty(_ p: Painter, _ r: Rect, looking: Bool) {
        if looking {
            p.quiet("", tr("Getting today's pictures…"), in: r)
            return
        }
        p.quiet(trouble.map { tr($0) } ?? "", "", [(tr("Try again"), Action("wall.retry"))], style: .accent, in: r)
    }

    /// What went wrong, or what a click did, over the cards' lower edge.
    private func drawNote(_ p: Painter, _ r: Rect, _ words: String, bad: Bool) {
        let w = min(r.w, p.measure(words, size: 11.5, weight: .semibold).w + 28)
        let pill = Rect(x: r.midX - w / 2, y: r.maxY - 32, w: w, h: 26)
        p.fill(pill, RGBA(0x14, 0x14, 0x16, 0xEE), radius: 13)
        p.text(words, in: pill.inset(dx: 12, dy: 0), size: 11.5, weight: .semibold, color: bad ? Painter.orange : .white, align: .centre)
    }

    // MARK: What happens

    /// Whether the wallpaper may be changed now. One that moves is gone for good when Condu changes it: that takes a second click.
    private func mayChange() -> Bool {
        guard moving, current == .yours else { return true }
        if let until = warned, until > nowMs {
            warned = nil
            return true
        }
        warned = nowMs + 6000
        trouble = nil
        note = (tr("Condu can't bring this moving wallpaper back. Click again to change it."), nowMs + 6000)
        redraw(after: 6000)
        return false
    }

    override func act(_ action: Action) {
        switch action.id {
        case "wall.section":
            guard let s = WallSection(rawValue: action.arg), s != section else { return }
            section = s
            sectionPicked = true
            pointed = nil
            trouble = nil
            note = nil
            scroll.jump(to: 0)
            // Only the cards on view are held: the other section's are read again when it is looked at.
            cards = cards.filter { $0.key == .yours }
            look()
        case "wall.pick":
            let pick = WallPick(name: action.arg)
            if changes.running == nil, current == pick { return }
            guard mayChange() else { break }
            trouble = nil
            note = nil
            if let now = changes.click(pick) { jobs.choose(now) }
        case "wall.daily":
            let on = daily != section
            guard !on || mayChange() else { break }
            host.setConfig(table: "wallpapers", key: "section", value: ConfigEdit.literal(section.rawValue))
            host.setConfig(table: "wallpapers", key: "daily", value: ConfigEdit.literal(on))
            trouble = nil
            note = (on ? trf("A new picture from “{}” every day", tr(section.title)) : tr("No new picture every day"), nowMs + 2600)
            redraw(after: 2600)
            pace()
            if on {
                dailyAt = nil
                seeToDaily()
            }
        case "wall.retry":
            shelves[section]?.looked = nil
            trouble = nil
            look()
        default: return
        }
        host.redraw()
    }

    override func debugState() -> [String: Any] {
        let shelf = shelves[section] ?? Shelf()
        var out: [String: Any] = ["section": section.rawValue, "pictures": shelf.pictures.count, "cards": cards.count, "looking": shelf.looking,
                                  "changing": changes.marked != nil, "daily": daily?.rawValue ?? "", "dailyRunning": dailyRunning, "moving": moving,
                                  "first": shelf.pictures.first?.id ?? ""]
        if let c = current { out["current"] = c.name }
        if let g = got { out["got"] = Int((g * 100).rounded()) }
        if let t = trouble { out["trouble"] = t }
        return out
    }

    /// Pictures as if fetched, for pictures and tests.
    func pretend(_ section: WallSection, _ pictures: [WallPicture], current: WallPick?, cards: [WallPick: NSImage], trouble: String? = nil,
                 looking: Bool = false, changing: WallPick? = nil, got: Double? = nil) {
        self.section = section
        sectionPicked = true
        shelves[section] = Shelf(pictures: pictures, looking: looking, looked: looking ? nil : (nowMs, today, trouble == nil))
        self.current = current
        self.cards = cards
        self.trouble = trouble
        changes = WallChanges()
        if let c = changing { _ = changes.click(c) }
        self.got = got
        open = true
    }
}
