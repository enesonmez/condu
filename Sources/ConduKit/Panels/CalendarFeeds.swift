// The calendars the user follows by their secret link (Google Calendar,
// Outlook, Todoist): read only, never written to. The links are kept sealed
// in calendars.json; the events are fetched now and every half hour and kept
// in memory only. Nothing is fetched, and no timer runs, while no calendar
// is followed.

import AppKit
import ConduCore

final class CalendarFeeds {
    private unowned let host: PanelHost
    private(set) var state = FeedState()
    private var loaded = false
    private var nextID = 1
    private var again: Timer?
    private var soon: Timer?
    private var noted = Set<Feeds.Noted>()
    private var fetching = false
    /// Calendars whose link couldn't be opened this time (the Keychain said no): written back as they were, not lost.
    private var unopened: [KeptFeed] = []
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
        let sealer = self.sealer
        for k in kept.load([]) {
            // One whose link can't be opened (another Mac's file, or no key just now) is not followed.
            if let link = sealer.open(k.link) {
                state.feeds.append(Feed(id: newID(), name: k.name, link: link, colourIndex: k.colour))
            } else {
                unopened.append(k)
            }
        }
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

    private func schedule() {
        again?.invalidate()
        again = nil
        guard !state.feeds.isEmpty else { return }
        let t = Timer(timeInterval: Feeds.every, repeats: false) { [weak self] _ in self?.fetchAll() }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)
        again = t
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

    /// Reads every calendar again; one that can't be read keeps its events.
    func fetchAll() {
        load()
        guard !fetching, !state.feeds.isEmpty else {
            schedule()
            return
        }
        fetching = true
        let feeds = state.feeds.map { ($0.id, $0.link) }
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
                self.state.apply(fetched)
                self.schedule()
                self.check()
                self.host.redraw()
            }
        }
    }

    // MARK: The note before an event

    /// Says which events are about to begin, and waits for the next one.
    func check() {
        soon?.invalidate()
        soon = nil
        guard host.config.calendar.eventReminders, !state.events.isEmpty else { return }
        let now = WallClock.minutes()
        let events = state.events.map { $0.event }
        for e in Feeds.due(events, now: now, noted: noted) {
            noted.insert(Feeds.Noted(e))
            host.show(Popup(kind: .message, symbols: ["calendar"], title: String(e.title.prefix(200)), body: DateText.time(e.start),
                            action: Action("tab", PanelID.calendar.rawValue), canWait: true, key: "event.\(e.start).\(e.title.prefix(40))"))
        }
        // Old ones need not be remembered.
        noted = noted.filter { $0.start > now - 60 }
        // Only for the next one, however far off it is: no looking at the clock in between.
        let next = events.filter { !$0.allDay && $0.start - Feeds.noteBefore > now }.map { $0.start - Feeds.noteBefore }.min()
        guard let at = next else { return }
        let wait = WallClock.date(minutes: at).timeIntervalSince(Now.date)
        let t = Timer(timeInterval: max(0.2, wait + 0.05), repeats: false) { [weak self] _ in self?.check() }
        t.tolerance = wait > 120 ? 1 : 0.1
        RunLoop.main.add(t, forMode: .common)
        soon = t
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
        if let why = state.noRoom(for: link) {
            state.check = why
            return
        }
        state.check = .checking
        let reader = self.reader
        let work = host.services.work
        work.run { [weak self] in
            let found = reader.read(link)
            work.main {
                guard let self = self else { return }
                // Asked again: the list may have changed while it was read.
                switch found {
                case .failure(let why): self.state.check = why.check
                case .success(let got):
                    if let why = self.state.noRoom(for: link) {
                        self.state.check = why
                    } else {
                        let name = got.name ?? Feeds.nameFromLink(link)
                        let id = self.newID()
                        self.state.feeds.append(Feed(id: id, name: name, link: link, colourIndex: self.state.freeColour, count: got.events.count))
                        self.state.events.append(contentsOf: got.events.map { (id, $0) })
                        self.save()
                        self.state.check = .found(name: name, events: got.events.count)
                        self.schedule()
                        self.check()
                    }
                }
                self.host.redraw()
            }
        }
    }

    /// Stops following calendar `i`; its link is forgotten.
    func remove(_ i: Int) {
        load()
        guard state.drop(at: i) else { return }
        save()
        state.check = .idle
        if state.feeds.isEmpty { stop() } else { check() }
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
        case .tooMany: return (tr("Up to 8 calendars can be followed."), false)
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
