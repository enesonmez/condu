// The calendars the user follows by their secret link (Google Calendar,
// Outlook, Todoist): read only, never written to. The links are kept sealed
// in calendars.json; the events are fetched now, every half hour, and when the tab
// is opened after a while, and kept in memory only. Nothing is fetched, and no timer runs, while no calendar
// is followed.

import AppKit
import ConduCore

final class CalendarFeeds {
    private unowned let host: PanelHost
    private(set) var state = FeedState()
    private var loaded = false
    private var nextID = 1
    /// When the calendars are read next. (Internal, for the tests.)
    private(set) var again: Timer?
    /// The events may be others, or their time has moved on.
    var changed: () -> Void = {}
    private var soon: Timer?
    private var noted = Set<Feeds.Noted>()
    private var fetching = false
    /// When the calendars were last read, by the clock that goes on while the Mac sleeps (the timer's does not).
    private var lastRead: Date?
    /// Calendars whose link couldn't be opened this time: written back as they were, not lost.
    private(set) var unopened: [KeptFeed] = []
    /// Where the key stands that opens those links.
    enum Lock {
        /// It is there, or no calendar waits for it.
        case open
        /// macOS would ask for the user's password first. It is let to only after the button was pressed (`unlock`).
        case asks
        /// The question is on the screen.
        case asking
        /// The user said no.
        case refused
    }
    private(set) var lock = Lock.open
    private var kept: Kept<[KeptFeed]> { Kept("calendars.json", gate: host.gate) }
    private var sealer: Sealer { host.services.sealer(host.gate) }

    init(host: PanelHost) {
        self.host = host
    }

    private func newID() -> Int {
        nextID += 1
        return nextID - 1
    }

    /// The calendars, read from disk the first time.
    func load() {
        guard !loaded else { return }
        loaded = true
        unopened = kept.load([])
        open()
    }

    /// Follows the kept calendars whose link can be opened without macOS
    /// asking; true when there was one. The others (no key just now, or
    /// another Mac's file) wait in `unopened`.
    @discardableResult
    private func open() -> Bool {
        guard !unopened.isEmpty else {
            lock = .open
            return false
        }
        let sealer = self.sealer
        let before = state.feeds.count
        unopened = unopened.filter { k in
            guard let link = sealer.open(k.link) else { return true }
            state.feeds.append(Feed(id: newID(), name: k.name, link: link, colourIndex: k.colour))
            return false
        }
        if unopened.isEmpty || !sealer.asks { lock = .open } else if lock == .open { lock = .asks }
        return state.feeds.count > before
    }

    /// The tab was opened. An event added a moment ago shouldn't wait for the next half hour. And the key may have been
    /// unlocked elsewhere (a private copy in the Clipboard tab): looks again without asking.
    func look() {
        load()
        if let last = lastRead, Now.date.timeIntervalSince(last) >= Feeds.stale { fetchAll() }
        guard !unopened.isEmpty, lock != .asking else { return }
        if open() { fetchAll() }
        host.liveChanged()
    }

    /// The user pressed the button: macOS may ask now. Its window waits for
    /// the answer, so this is done in the background.
    func unlock() {
        load()
        guard lock == .asks || lock == .refused else { return }
        lock = .asking
        let sealer = self.sealer
        let work = host.services.work
        work.run { [weak self] in
            let got = sealer.unlock()
            work.main {
                guard let self = self else { return }
                self.lock = got ? .open : .refused
                if got, self.open() { self.fetchAll() }
                self.host.liveChanged()
                self.host.redraw()
            }
        }
    }

    /// Forgets calendar `i` of those that couldn't be opened.
    func forget(_ i: Int) {
        load()
        guard unopened.indices.contains(i), lock != .asking else { return }
        unopened.remove(at: i)
        if unopened.isEmpty { lock = .open }
        save()
        host.liveChanged()
    }

    private func save() {
        let sealer = self.sealer
        let list: [KeptFeed] = state.feeds.compactMap { f in
            // Never the link itself.
            guard let sealed = sealer.seal(f.link) else {
                Log.debug("sealing the link of calendar \(f.id) failed: it isn't kept")
                return nil
            }
            return KeptFeed(name: f.name, link: sealed, colour: f.colourIndex)
        }
        kept.save(list + unopened)
    }

    // MARK: Fetching

    func start() {
        load()
        guard !state.feeds.isEmpty else { return }
        fetchAll()
    }

    func stop() {
        again?.invalidate()
        again = nil
        soon?.invalidate()
        soon = nil
    }

    /// The Mac woke up: reads soon if the last read is half an hour old by the clock, however long of that it slept.
    /// (Not at once: the network takes a few seconds to come back, and a failed read waits for the next half hour.)
    func wake() {
        guard let last = lastRead, Now.date.timeIntervalSince(last) >= Feeds.every else { return }
        schedule(in: 20)
    }

    private func schedule(in wait: TimeInterval = Feeds.every, unread: Bool = false) {
        again?.invalidate()
        again = nil
        guard !state.feeds.isEmpty else { return }
        again = Timer.main(wait, repeats: false, tolerance: wait / 30) { [weak self] _ in self?.fetchAll(unread: unread) }
    }

    /// How often in a row those never read were asked again.
    private var tries = 0
    /// The zone changed while they were read.
    private var moved = false

    /// The Mac is in another time zone: what was read is in the clock of the old one, and counts as not read yet.
    func zoneChanged() {
        moved = fetching
        tries = 0
        for i in state.feeds.indices { state.feeds[i].count = nil }
        fetchAll()
    }

    /// What reading one calendar needs, taken on the main thread.
    private struct Reader {
        let net: NetSource
        let today: Day
        let local: ICS.Local
        let nameless: String

        func read(_ link: String) -> Result<(name: String?, events: [CalEvent]), FeedProblem> {
            guard let data = net.bytes(link, most: Feeds.mostBytes) else { return .failure(.noAnswer) }
            return Feeds.read(data, today: today, local: local, nameless: nameless)
        }
    }

    private var reader: Reader {
        Reader(net: host.services.net, today: WallClock.today(), local: ICS.local(), nameless: tr("Busy"))
    }

    /// Reads every calendar again, or only those never read yet; one that can't be read keeps its events.
    func fetchAll(unread: Bool = false) {
        load()
        guard !fetching, !state.feeds.isEmpty else {
            schedule()
            return
        }
        fetching = true
        let feeds = state.feeds.filter { !unread || $0.count == nil }.map { ($0.id, $0.link) }
        let reader = self.reader
        let work = host.services.work
        work.run { [weak self] in
            let fetched: [(feed: Int, events: [CalEvent]?)] = feeds.map { id, link in
                let found = try? reader.read(link).get().events
                // The link is secret: never in the log.
                if found == nil { Log.debug("calendar \(id) couldn't be read") }
                return (id, found)
            }
            work.main {
                guard let self = self else { return }
                self.fetching = false
                if self.moved { return self.zoneChanged() }
                if !unread { self.lastRead = Now.date }
                self.state.apply(fetched)
                self.tries = self.state.feeds.contains { $0.count == nil } ? self.tries + 1 : 0
                if (1...Feeds.unreadTries).contains(self.tries) { self.schedule(in: Feeds.unreadEvery, unread: true) } else { self.schedule() }
                self.check()
                self.host.redraw()
            }
        }
    }

    // MARK: The note before an event

    /// Says which events are about to begin or have begun, and waits for the next one.
    func check() {
        changed()
        soon?.invalidate()
        soon = nil
        let config = host.config.calendar, before = Feeds.notes(config)
        guard !before.isEmpty, !state.events.isEmpty else { return }
        let now = WallClock.minutes()
        let events = state.events.map { $0.event }
        for n in Feeds.due(events, now: now, before: before, noted: noted) {
            noted.insert(n)
            // (Words that stay true: it may have to wait before it is seen. One that waits gives way to the next about its event.)
            let time = DateText.time(n.start)
            var popup = Popup(kind: .message, symbols: ["calendar"], title: String(n.title.prefix(200)), body: n.before == 0 ? trf("Started: {}", time) : time,
                              action: Action("tab", PanelID.calendar.rawValue), canWait: true, key: "event.\(n.start).\(n.title.prefix(40))",
                              sound: config.sound)
            popup.starts = n.start
            host.show(popup)
        }
        // Old ones need not be remembered.
        noted = noted.filter { $0.start > now - 60 }
        // Only for the next one, however far off it is: no looking at the clock in between.
        guard let at = Feeds.nextNote(events, now: now, before: before) else { return }
        soon = Timer.when(at) { [weak self] _ in self?.check() }
    }

    // MARK: Adding and removing

    /// Follows the calendar behind a link: checked first, in the background.
    func add(_ text: String) {
        load()
        guard let link = Feeds.normalLink(text) else {
            state.check = .notALink
            return
        }
        // One at a time.
        guard state.check != .checking else { return }
        if let why = noRoom(for: link) {
            state.check = why
            return
        }
        state.check = .checking
        let reader = self.reader
        let sealer = self.sealer
        let work = host.services.work
        work.run { [weak self] in
            let found = reader.read(link)
            // Its link is kept sealed. Pasting it was the user's doing, so macOS may ask for the key here.
            let key = (try? found.get()) == nil || sealer.unlock()
            work.main {
                guard let self = self else { return }
                // Asked again: the list may have changed while it was read.
                switch found {
                case .failure(let why): self.state.check = why.check
                case .success where !key: self.state.check = .noKey
                case .success(let got):
                    // With the key here, those that waited for it are followed too.
                    let more = self.open()
                    if let why = self.noRoom(for: link) {
                        self.state.check = why
                    } else {
                        let name = got.name ?? Feeds.nameFromLink(link)
                        let id = self.newID()
                        self.state.feeds.append(Feed(id: id, name: name, link: link, colourIndex: self.state.freeColour, count: got.events.count))
                        self.state.events.append(contentsOf: got.events.map { (id, $0) })
                        self.save()
                        self.state.check = .found(name: name, events: got.events.count)
                        self.lastRead = Now.date
                        self.schedule()
                        self.check()
                    }
                    if more {
                        self.fetchAll()
                        self.host.liveChanged()
                    }
                }
                self.host.redraw()
            }
        }
    }

    /// Those that wait for the key count too.
    private func noRoom(for link: String) -> FeedCheck? {
        state.noRoom(for: link) ?? (state.feeds.count + unopened.count >= Feeds.mostFeeds ? .tooMany : nil)
    }

    /// Stops following calendar `i`; its link is forgotten.
    func remove(_ i: Int) {
        load()
        guard state.drop(at: i) else { return }
        save()
        state.check = .idle
        if state.feeds.isEmpty { stop() }
        check()
    }

    /// Forgets what the last link came to (the list was closed).
    func settle() {
        if state.check != .checking { state.check = .idle }
    }

    /// What the last link added came to, and whether that is good (true), bad (false) or neither.
    var words: (text: String, good: Bool?) {
        switch state.check {
        case .idle: return (tr("Only read: Condu never changes your calendar."), nil)
        case .checking: return (tr("Checking the link…"), nil)
        case .found(let name, let events):
            return (events == 1 ? trf("Found 1 event in {} ✓", name) : trf("Found {} events in {} ✓", events, name), true)
        case .notALink: return (tr("That isn't a calendar link: copy the link first, then press Paste link."), false)
        case .notCalendar: return (tr("That link gives a web page, not a calendar: copy the secret (iCal) address."), false)
        case .noAnswer: return (tr("The link didn't answer: check the internet connection, or copy it again."), false)
        case .already: return (tr("That calendar is here already."), nil)
        case .noKey: return (tr("The link can't be kept without Condu's key: press Paste link again and allow it."), false)
        case .tooMany: return (tr("Up to 8 calendars can be followed."), false)
        }
    }

    /// What to say about the key while calendars wait for it; nil when none does.
    var lockWords: String? {
        switch lock {
        case .open: return nil
        case .asks: return tr("macOS will ask for your Mac's password before Condu opens their links. Choose Always Allow.")
        case .asking: return tr("Answer macOS' question…")
        case .refused: return tr("macOS didn't give Condu the key. Nothing is lost: you can try again.")
        }
    }

    /// Calendars and events as if fetched, for pictures and tests.
    func pretend(_ names: [String], _ events: [(Int, CalEvent)]) {
        loaded = true
        state = FeedState()
        state.feeds = names.enumerated().map { i, n in
            Feed(id: i, name: n, link: "", colourIndex: i, count: events.filter { $0.0 == i }.count)
        }
        state.events = events.map { ($0.0, $0.1) }
        nextID = names.count
    }
}
