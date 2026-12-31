// The slow work of the Wallpapers tab, done in the background one job at a
// time: a section's list for today, the small cards, fetching a picture and
// cutting it to the screen, putting it on the desktop, and going back to the
// user's own wallpaper. Everything is kept in `wallpapers/` in the data
// folder. Of the user's own wallpaper only its place is remembered: the
// file itself is never copied, moved or changed.

import AppKit
import ConduCore

/// What the background jobs tell the tab (on the main thread).
enum WallNews {
    case pictures(WallSection, [WallPicture])
    /// What the desktop shows.
    case current(WallPick)
    case card(WallPick, NSImage)
    /// Whether the user's own is one that moves: macOS doesn't say which, so Condu can't put it back.
    case moving(Bool)
    /// Such a one was on this screen (nil: on all there are), and only System Settings can put it there again.
    case pickAgain(String?)
    /// The section's list is up to date, or why not.
    case looked(WallSection, String?)
    /// The section gave way to something the user asked for since: not all of its cards are there.
    case unfinished(WallSection)
    /// How much of the picture that was clicked is here (0 to 1).
    case got(Double)
    /// A change is done, or why not.
    case changed(String?)
    /// The picture of the day is up, or why not.
    case daily(String?)
}

final class WallpaperJobs {
    // What went wrong, in English: the tab translates them where it shows them.
    static let offline = "The picture service didn't answer"
    static let notSet = "macOS didn't take the picture"
    static let notKept = "Couldn't remember your own wallpaper, so nothing was changed"
    /// Not said to the user: the picture of the day waits for the next look, or nobody wants it any more.
    static let later = "later", unwanted = "unwanted"
    static let notSaved = "Couldn't save the picture"
    static let noOwn = "There is no wallpaper of your own to go back to"
    /// Posted (on the main thread) when Condu has changed the desktop's picture.
    static let desktopChanged = NSNotification.Name("dev.condu.mac.desktopChanged")
    /// A larger card is refused.
    private static let cardBytes = 4 * 1024 * 1024

    private let gate: FileGate
    private let net: NetSource
    private let desktop: Desktop
    private let work: Work
    private let news: (WallNews) -> Void
    /// The section a new picture is wanted from every day, asked on the main thread; nil when none is, or the tab is gone.
    private let wanted: () -> WallSection?
    private let folder: URL
    private let small: URL
    /// Counts what was asked for (on the main thread), so that fetching the small cards can give way to something newer.
    private var asked = 0

    init(host: PanelHost, wanted: @escaping () -> WallSection?, news: @escaping (WallNews) -> Void) {
        self.wanted = wanted
        gate = host.gate
        net = host.services.net
        desktop = host.services.desktop
        work = host.services.work
        self.news = news
        folder = FileGate.resolved(host.gate.dataDir).appendingPathComponent("wallpapers")
        small = folder.appendingPathComponent("small")
    }

    /// The tab is switched off: no more cards are fetched.
    func stop() { asked += 1 }

    private func send(_ n: WallNews) {
        let news = self.news
        work.main { news(n) }
    }

    // MARK: Files

    private func ready() {
        try? gate.makeDirectory(folder)
        try? gate.makeDirectory(small)
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private func read<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func write<T: Encodable>(_ name: String, _ value: T) -> Bool {
        guard let data = try? JSONEncoder().encode(value) else { return false }
        return (try? gate.write(data, to: folder.appendingPathComponent(name))) != nil
    }

    /// What is kept between runs. Not there yet is fine; there but unreadable
    /// isn't: writing it anew would forget the user's own wallpaper.
    private func readKept() -> WallKept? {
        let url = folder.appendingPathComponent("kept.json")
        guard exists(url) else { return WallKept() }
        guard let data = try? Data(contentsOf: url), let kept = try? JSONDecoder().decode(WallKept.self, from: data) else {
            Log.debug("kept.json of the wallpapers can't be read")
            return nil
        }
        return kept
    }

    private func smallFile(_ id: String) -> URL {
        small.appendingPathComponent("\(id).jpg")
    }

    private func card(_ url: URL) -> NSImage? {
        guard let cg = PictureTools.small(url, side: WallSources.thumb.w) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    private func sendCard(_ pick: WallPick, _ url: URL) {
        if let image = card(url) { send(.card(pick, image)) }
    }

    /// The user's own is no small file: opening it takes some 100 ms, at every opening of the tab. So its card is kept
    /// until it is another picture. (Only looked at in turn.)
    private var own: (of: String, card: NSImage)?

    private func sendOwn(_ path: String) {
        let file = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        let written = (try? FileManager.default.attributesOfItem(atPath: file))?[.modificationDate] as? Date
        let of = "\(path) \(written?.timeIntervalSince1970 ?? 0)"
        if own?.of != of { own = card(URL(fileURLWithPath: path)).map { (of, $0) } }
        if let own = own { send(.card(.yours, own.card)) }
    }

    // MARK: A section's pictures

    /// Fills a section: what is kept at once, then (with `refresh`) what is new.
    func look(_ section: WallSection, refresh: Bool) {
        let slots = desktop.slots(), size = desktop.screenSize, standIn = desktop.standIn
        let today = WallClock.today().number
        let home = gate.home.path
        asked += 1
        let turn = asked
        work.inTurn { [self] in
            ready()
            let known: WallListed = read(WallSources.listFile(section)) ?? WallListed()
            send(.pictures(section, known.pictures))
            let now = WallDesk.current(slots, folder: folder.path)
            send(.current(now))
            // The user's own: on the desktop, or where it was when ours went up.
            let shown = now == .yours ? slots.map(\.path).filter { !$0.isEmpty } : []
            let own = shown.isEmpty ? readKept()?.yours.map(\.path).filter { !$0.isEmpty } ?? [] : shown
            send(.moving(own.contains { $0 == standIn }))
            if let path = own.first(where: { $0 != standIn }), WallDesk.readsWithoutAsking(path, home: home) { sendOwn(path) }
            for p in known.pictures { sendCard(.picture(p.id), smallFile(p.id)) }
            if refresh, !lookForNew(section, known, size: size, today: today, turn: turn) { send(.unfinished(section)) }
        }
    }

    /// Today's pictures of a section, asked for once a day (the picture of
    /// the day can change at any time).
    private func todays(_ section: WallSection, size: PixelSize, today: Int) -> WallListed? {
        let known: WallListed = read(WallSources.listFile(section)) ?? WallListed()
        if WallSources.stillGood(known, section: section, day: today) { return known }
        let net = self.net
        guard let got = WallSources.fetch(section, day: today, size: size, json: { net.json($0) }), !got.isEmpty else { return nil }
        let new = WallListed(day: today, pictures: got)
        if !write(WallSources.listFile(section), new) { Log.debug("a wallpaper list wasn't saved") }
        return new
    }

    /// False when something newer was asked for meanwhile: the user would wait for all these cards.
    private func lookForNew(_ section: WallSection, _ known: WallListed, size: PixelSize, today: Int, turn: Int) -> Bool {
        func givesWay() -> Bool { work.onMain { asked != turn } }
        if givesWay() { return false }
        guard let new = todays(section, size: size, today: today) else {
            send(.looked(section, WallpaperJobs.offline))
            return true
        }
        if new.pictures != known.pictures { send(.pictures(section, new.pictures)) }
        for p in new.pictures {
            if givesWay() { return false }
            let file = smallFile(p.id)
            if exists(file) {
                if !known.pictures.contains(p) { sendCard(.picture(p.id), file) }
                continue
            }
            guard let address = WallSources.address(p.id, size: WallSources.thumb, small: true),
                  let bytes = net.bytes(address, most: WallpaperJobs.cardBytes), WallSources.isPicture(bytes),
                  (try? gate.write(bytes, to: file)) != nil else { continue }
            sendCard(.picture(p.id), file)
        }
        tidy(work.onMain { desktop.slots() })
        send(.looked(section, nil))
        return true
    }

    /// Deletes what nothing needs any more: old pictures off the desktop and
    /// cards no section lists.
    private func tidy(_ slots: [DeskSlot]) {
        let fm = FileManager.default
        let listed = WallSection.allCases.flatMap { (read(WallSources.listFile($0)) ?? WallListed()).pictures }
        for name in WallDesk.cardsToGo((try? fm.contentsOfDirectory(atPath: small.path)) ?? [], listed: listed) {
            try? gate.remove(small.appendingPathComponent(name))
        }
        let files: [(name: String, written: Double)] = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []).map { name in
            let written = (try? fm.attributesOfItem(atPath: folder.appendingPathComponent(name).path))?[.modificationDate] as? Date
            return (name, written?.timeIntervalSince1970 ?? 0)
        }
        for name in WallDesk.canGo(files, slots: slots, folder: folder.path) { try? gate.remove(folder.appendingPathComponent(name)) }
    }

    // MARK: Changing the desktop

    /// The picture cut to the screen, as a file; or why not.
    private func fullFile(_ id: String, size: PixelSize, _ got: ((Double) -> Void)?) -> Result<URL, WallError> {
        ready()
        let file = folder.appendingPathComponent(WallSources.fileName(id, size: size))
        if exists(file) { return .success(file) }
        guard let address = WallSources.address(id, size: size, small: false), let bytes = net.bytes(address, most: WallSources.mostBytes, got),
              WallSources.isPicture(bytes) else { return .failure(WallError(WallpaperJobs.offline)) }
        guard let cut = PictureTools.cut(bytes, to: size), (try? gate.write(cut, to: file)) != nil else {
            return .failure(WallError(WallpaperJobs.notSaved))
        }
        return .success(file)
    }

    private struct WallError: Error {
        let words: String
        init(_ words: String) { self.words = words }
    }

    /// Why the picture of the day must not go up now, nil when it may: the user has changed their mind while it was
    /// fetched, or an app is in full screen (it comes by itself, maybe over a film). `section`: nil for any.
    private func notNow(_ section: WallSection?) -> String? {
        work.onMain {
            guard let wanted = wanted(), section == nil || section == wanted else { return WallpaperJobs.unwanted }
            return desktop.fullscreen ? WallpaperJobs.later : nil
        }
    }

    /// Puts picture `id` on every screen (or on those of `screens`), remembering the user's own first; `not` is asked
    /// before it is fetched and again before it goes up. Gives back why it didn't work, if it didn't.
    private func putUp(_ id: String, size: PixelSize, unless not: () -> String? = { nil }, on screens: [String]? = nil,
                       _ got: ((Double) -> Void)? = nil) -> String? {
        if let why = not() { return why }
        let file: URL
        switch fullFile(id, size: size, got) {
        case .failure(let e): return e.words
        case .success(let f): file = f
        }
        let trouble: String? = work.onMain {
            if let why = not() { return why }
            let slots = desktop.slots()
            guard !slots.isEmpty else { return WallpaperJobs.notSet }
            guard let kept = readKept() else { return WallpaperJobs.notKept }
            let next = WallDesk.remember(slots, kept, folder: folder.path)
            if next != kept, !write("kept.json", next) { return WallpaperJobs.notKept }
            return desktop.setAll(file.path, on: screens) ? nil : WallpaperJobs.notSet
        }
        if let t = trouble { return t }
        // macOS says "done" at once and reports the old picture for a moment more.
        return settled({ WallDesk.allShow($0, file.path, on: screens) }) ? nil : WallpaperJobs.notSet
    }

    /// Notes what is up now. Only once it is up: a picture of the day that didn't go up is tried again.
    private func note(_ change: (inout WallKept) -> Void) {
        guard let kept = readKept() else { return }
        var next = kept
        change(&next)
        if next != kept, !write("kept.json", next) { Log.debug("what went up wasn't noted") }
    }

    /// Waits, off the main thread, until the desktop reports what `done` asks for.
    private func settled(_ done: ([DeskSlot]) -> Bool) -> Bool {
        WallDesk.settled(done, now: { work.onMain { desktop.slots() } }, pause: { work.pause(WallDesk.settleStep) })
    }

    /// The user's own wallpaper again, from where it was. A screen that had one that moves is left as it is: the file macOS
    /// named for it is another picture.
    private func putBack() -> String? {
        var wanted: [DeskSlot] = [], moving: [String] = []
        let trouble: String? = work.onMain {
            guard let kept = readKept() else { return WallpaperJobs.notKept }
            guard kept.yours.contains(where: { !$0.path.isEmpty }) else { return WallpaperJobs.noOwn }
            wanted = WallDesk.ownSlots(kept, now: desktop.slots())
            moving = wanted.filter { $0.path == desktop.standIn }.map { desktop.name($0.screen) }
            wanted.removeAll { $0.path == desktop.standIn }
            var ok = true
            for s in wanted where !s.path.isEmpty { ok = desktop.set(s) && ok }
            return ok ? nil : WallpaperJobs.notSet
        }
        if let t = trouble { return t }
        if let first = moving.first { send(.pickAgain(wanted.isEmpty ? nil : first)) }
        guard !wanted.isEmpty else { return nil }
        let folder = self.folder.path
        return settled({ WallDesk.ownIsBack($0, wanted: wanted, folder: folder) }) ? nil : WallpaperJobs.notSet
    }

    private func afterChange() {
        let slots = work.onMain { desktop.slots() }
        guard !slots.isEmpty else { return }
        send(.current(WallDesk.current(slots, folder: folder.path)))
        work.main { NotificationCenter.default.post(name: WallpaperJobs.desktopChanged, object: nil) }
        tidy(slots)
    }

    /// Changes the wallpaper, as clicked.
    func choose(_ pick: WallPick) {
        asked += 1
        let size = desktop.screenSize
        work.inTurn { [self] in
            let trouble: String?
            switch pick {
            case .yours: trouble = putBack()
            case .picture(let id): trouble = putUp(id, size: size) { [self] in send(.got($0)) }
            }
            if trouble == nil {
                note { $0.byHand = pick != .picture($0.daily) }
                afterChange()
            }
            send(.changed(trouble))
        }
    }

    /// Puts the section's picture of the day up if it hasn't been yet.
    func daily(_ section: WallSection) {
        asked += 1
        let size = desktop.screenSize
        let today = WallClock.today().number
        work.inTurn { [self] in
            // (Before any list is asked for: in full screen every change of the Space comes here.)
            if let why = notNow(section) {
                send(.daily(why))
                return
            }
            ready()
            guard let first = todays(section, size: size, today: today)?.pictures.first else {
                send(.daily(WallpaperJobs.offline))
                return
            }
            guard let kept = readKept() else {
                send(.daily(WallpaperJobs.notKept))
                return
            }
            if kept.daily == first.id {
                send(.daily(bringUp(kept, size: size)))
                return
            }
            let trouble = putUp(first.id, size: size, unless: { notNow(section) })
            if trouble == nil {
                note { ($0.daily, $0.byHand) = (first.id, false) }
                afterChange()
            }
            send(.daily(trouble))
        }
    }

    /// Screens have come or gone: one that is back may show a picture of ours of days ago. Asks no service for a list.
    func screensChanged() {
        let size = desktop.screenSize
        work.inTurn { [self] in send(.daily(readKept().flatMap { bringUp($0, size: size) })) }
    }

    /// Puts the last picture of the day on the screens that weren't there when it went up; gives back why it didn't work.
    private func bringUp(_ kept: WallKept, size: PixelSize) -> String? {
        let late = WallDesk.behind(work.onMain { desktop.slots() }, kept, folder: folder.path)
        guard !late.isEmpty else { return nil }
        let trouble = putUp(kept.daily, size: size, unless: { notNow(nil) }, on: late)
        if trouble == nil { afterChange() }
        return trouble
    }
}
