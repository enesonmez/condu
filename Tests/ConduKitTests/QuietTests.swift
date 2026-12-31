// What Condu must not do: draw what nobody sees, ask macOS what it doesn't need, wake the Mac for nothing.
// Each of these cost something once and showed nowhere but in the battery (docs/footprint.md).

import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct Quiet {
    @Test func aLookAheadTakesNoLongerForAFullCalendar() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        let from = WallClock.minutes() + 3000
        panel.feeds.pretend(["Work"], (0..<20_000).map { i in (0, CalEvent(title: "Meeting", start: from + i * 20, end: from + i * 20 + 15, allDay: false)) })
        panel.start()
        defer { panel.stop() }
        // Beside the way it must not go, on the same Mac: a limit in milliseconds failed on a slow one. The quickest of five.
        func ms(_ work: () -> Void) -> Double {
            (0..<5).map { _ in
                let t = ProcessInfo.processInfo.systemUptime
                work()
                return (ProcessInfo.processInfo.systemUptime - t) * 1000
            }.min()!
        }
        let took = ms { panel.feeds.changed() }
        let slow = ms { _ = panel.feeds.state.events.map { $0.event }.map { (title: $0.title, at: WallClock.date(minutes: $0.start)) }.min { $0.at < $1.at } }
        #expect(took < slow * 0.75, "\(took) ms on the main thread; to work out when each event is, \(slow) ms")
    }

    @Test func aDayFullOfEventsDrawsOnlyTheRowsThatShow() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let panel = CalendarPanel(host: host)
        let day = WallClock.today().number * WallClock.dayMin
        panel.opened()
        panel.feeds.pretend(["Work"], (0..<60).map { i in (0, CalEvent(title: "Meeting \(i)", start: day + i * 20, end: day + i * 20 + 15, allDay: false)) })
        defer { panel.closed() }
        let seen = TextWork.look(instead: { $0 }) {
            _ = Painter.picture(width: 608, height: 204, theme: host.theme) { panel.draw($0, Rect(x: 0, y: 0, w: 608, h: 204)) }
        }
        let rows = Set(seen.map(\.text.string).filter { $0.hasPrefix("Meeting ") })
        #expect((1..<12).contains(rows.count), "\(rows.count) rows drawn")
    }

    @Test func aTimerThatRunsLeavesTheTabInFrontAlone() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let panel = WidgetsPanel(host: host)
        panel.start()
        defer { panel.stop() }
        panel.act(Action("timer.start", "5"))
        host.isOpen = true
        host.redraws = 0
        NotificationCenter.default.post(name: ControlServer.clockMoved, object: nil)
        #expect(host.redraws == 0, "another tab is in front")
        host.isOpen = false
        NotificationCenter.default.post(name: ControlServer.clockMoved, object: nil)
        #expect(host.redraws == 1, "the closed island shows it")
        panel.opened()
        host.isOpen = true
        host.redraws = 0
        NotificationCenter.default.post(name: ControlServer.clockMoved, object: nil)
        #expect(host.redraws == 1)
        panel.closed()
    }

    @Test func screenTimeCountsWithoutDrawingTheTabInFront() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let panel = ScreenTimePanel(host: host)
        panel.start()
        defer { panel.stop() }
        host.isOpen = true
        host.redraws = 0
        (host.services.usage as! ScriptedUsage).say(.front)
        #expect(host.redraws == 0, "another tab is in front")
        panel.opened()
        host.redraws = 0
        (host.services.usage as! ScriptedUsage).say(.front)
        #expect(host.redraws == 1)
        panel.closed()
    }

    @Test func aWheelThatMovesNothingDrawsNothing() {
        let host = FakeHost()
        let panel = AIPanel(host: host)
        panel.opened()
        Draw.panel(panel, "ai/all")
        host.redraws = 0
        for _ in 0..<60 { panel.scrolled(dy: -10, x: 100, y: 100) }
        #expect(host.redraws == 0, "nothing to scroll here")
        panel.closed()
        // At the end of a list the fingers' swing goes on; back up it moves again.
        panel.scroll.fit(content: 500, view: 200)
        panel.scrolled(dy: -100_000, x: 60, y: 100)
        #expect(host.redraws == 1)
        for _ in 0..<60 { panel.scrolled(dy: -10, x: 60, y: 100) }
        #expect(host.redraws == 1, "it is at its end")
        panel.scrolled(dy: 10, x: 60, y: 100)
        #expect(host.redraws == 2)
    }

    /// A film says how far it is at every picture in it. `aFilmTells…` below has the converter's own half.
    @Test func aConversionBehindAnotherTabDrawsNothing() {
        let host = FakeHost()
        let converter = host.services.converter(host.gate) as! ScriptedConverter
        converter.parts = (0...100).map { Double($0) / 100 }
        let panel = ToolsPanel(host: host), held = HeldWork(host)
        panel.opened()
        held.release()
        let file = host.gate.home.appendingPathComponent("a.png")
        try? FileManager.default.createDirectory(at: host.gate.home, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: file.path, contents: Data([1]))
        panel.dropped([file])
        held.release()
        panel.act(Action("tools.to", ConvertTo.jpg.rawValue))
        panel.closed()
        host.redraws = 0
        held.release()
        #expect(converter.asked.count == 1 && host.redraws <= 1, "\(host.redraws) draws, \(converter.asked.count) jobs")
    }

    @Test func aPlayerThatMayNotBeAskedOrHasNoLengthWakesNobody() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = MusicPanel(host: host), source = host.services.music as! ScriptedMusic
        func every() -> Double { (panel.debugState()["every"] as? NSNumber)?.doubleValue ?? -1 }
        source.players = [.spotify]
        source.permissions = [.spotify: .unasked]
        panel.start()
        defer { panel.stop() }
        source.say(.spotify, ["Player State": "Playing", "Name": "Paper Boats", "Artist": "The Lanterns", "Album": "Low Tide", "Duration": 214_000])
        #expect(panel.isLive && every() == 0, "no edge is drawn for it")
    }

    @Test func aSongMovesTheEdgeOnlyWhileSomebodySeesItAndALongOneSeldom() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = MusicPanel(host: host), source = host.services.music as! ScriptedMusic
        func every() -> Double { (panel.debugState()["every"] as? NSNumber)?.doubleValue ?? -1 }
        func plays(_ ms: Int) {
            var t = Track(player: .spotify)
            (t.title, t.artist, t.durationMs, t.playing) = ("Paper Boats \(ms)", "The Lanterns", ms, true)
            source.answers = [.spotify: .track(t)]
            source.say(.spotify, ["Player State": "Playing", "Name": t.title, "Artist": t.artist, "Album": "", "Duration": ms])
        }
        source.players = [.spotify]
        panel.start()
        defer { panel.stop() }
        plays(214_000)
        #expect(every() == 3)
        host.onView = false
        panel.viewChanged()
        #expect(every() == 0, "hidden, paused, or the displays sleep")
        host.onView = true
        panel.viewChanged()
        #expect(every() == 3)
        plays(7_200_000)
        #expect(every() == 24, "a point of the edge in two hours")
    }

    @Test func searchLooksAtItsRowOnceAtAnOpening() {
        final class Counting: UsageSource {
            var asked = 0
            var idleMs = 0
            var playing = false
            func front() -> FrontApp? { nil }
            func running() -> [String] { [] }
            func running(of paths: [String]) -> Set<String> { asked += 1; return [] }
            func watch(_ changed: @escaping (UsageEvent) -> Void) {}
            func unwatch() {}
        }
        let host = FakeHost()
        let counted = Counting()
        host.services.slots["usage"] = counted as UsageSource
        let panel = SearchPanel(host: host)
        panel.opened()
        panel.act(Action("search.pick"))
        panel.act(Action("search.open", "/Applications/Safari.app"))
        panel.act(Action("search.picked"))
        panel.closed()
        #expect(panel.debugState()["row"] as? [String] == ["Safari"])
        counted.asked = 0
        panel.opened()
        #expect(counted.asked == 1, "\(counted.asked) times")
        panel.closed()
    }

    @Test func aSettingThatIsNotAboutPopupsAsksNothingOfBluetooth() {
        final class Counting: BluetoothSource {
            var asked = 0
            var permission: Permission { asked += 1; return .allowed }
            var on: Bool? { true }
            func devices() -> [BluetoothDevice] { [] }
            func connect(_ id: String) -> Bool { true }
            func disconnect(_ id: String) -> Bool { true }
            func watch(_ changed: @escaping (()) -> Void) -> Int { 1 }
            func unwatch(_ token: Int) {}
        }
        let host = FakeHost()
        let counted = Counting()
        host.services.slots["bluetooth"] = counted as BluetoothSource
        host.keep("controls.json", ["bluetooth": true])
        let popups = SystemPopups(services: host.services, gate: host.gate) { host.show($0) }
        defer { popups.stop() }
        popups.follow(Config.parse("").0.popups)
        let once = counted.asked
        popups.configChanged(Config.parse("[taskmgr]\nsort = \"memory\"\n").0.popups)
        #expect(once > 0 && counted.asked == once)
        popups.configChanged(Config.parse("[popups]\npower = false\n").0.popups)
        #expect(counted.asked == once + 1 && !popups.listening.contains("power"))
    }

    @Test func aConverterTellsOfItsWayInStepsThatCanBeSeen() {
        var told: [Double] = []
        let tell = Ahead { told.append($0) }
        for i in 0...100_000 { tell(Double(i) / 100_000) }
        #expect(told.first == 0 && told.last == 1 && told == told.sorted())
        #expect((200...501).contains(told.count), "\(told.count) times")
    }

    // MARK: Nobody is there

    @Test func theClipboardIsNotLookedAtWhileNobodyIsThereAndWhatCameIsTakenAfterwards() {
        let host = FakeHost()
        let panel = ClipboardPanel(host: host), board = host.services.pasteboard as! FakeBoard
        panel.start()
        defer { panel.stop() }
        func looks() -> Bool? { panel.debugState()["looks"] as? Bool }
        #expect(looks() == true)
        host.away = true
        panel.viewChanged()
        #expect(looks() == false && panel.debugState()["watching"] as? Bool == true)
        board.copy(PasteboardContent(text: "from a phone"))
        // A setting changed meanwhile doesn't start it, nor is what came taken for old.
        panel.configChanged()
        #expect(looks() == false)
        host.away = false
        panel.viewChanged()
        #expect(looks() == true && panel.debugState()["count"] as? Int == 1)
    }

    @MainActor @Test func aTimerRestsUntilItsEndWhileNobodyIsThere() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = WidgetsPanel(host: host)
        var rang = 0
        host.services.chime.play = { _ in rang += 1 }
        panel.start()
        defer { panel.stop() }
        func every() -> Double? { (panel.debugState()["every"] as? NSNumber)?.doubleValue }
        #expect(every() == -1, "nothing runs")
        panel.act(Action("timer.start"))
        #expect(every() == 1)
        host.away = true
        panel.viewChanged()
        #expect(every() == 0, "only its end is waited for")
        host.away = false
        panel.viewChanged()
        #expect(every() == 1)
        // Its end comes all the same, and on time.
        host.away = true
        TestClock.advance(minutes: (Double(panel.debugState()["leftMs"] as? Int ?? 0) - 300) / 60_000)
        panel.viewChanged()
        #expect(rang == 0 && every() == 0)
        let until = Date().addingTimeInterval(3)
        while rang == 0, Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        #expect(rang == 1 && host.popups.count == 1 && every() == -1)
    }

    /// The timer that waits counts the seconds the Mac runs, the countdown goes by its clock: that can be set back meanwhile.
    @MainActor @Test func aTimerRingsAlsoWhenTheClockWasSetBackWhileNobodyWasThere() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let panel = WidgetsPanel(host: host)
        var rang = 0
        host.services.chime.play = { _ in rang += 1 }
        panel.start()
        defer { panel.stop() }
        panel.act(Action("timer.start"))
        host.away = true
        TestClock.advance(minutes: (Double(panel.debugState()["leftMs"] as? Int ?? 0) - 300) / 60_000)
        panel.viewChanged()
        TestClock.advance(minutes: -400.0 / 60_000)
        let until = Date().addingTimeInterval(3)
        while rang == 0, Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        #expect(rang == 1)
    }

    @MainActor @Test func aPopupThatWaitedIsNotSpentOnDisplaysThatSleep() {
        island { island, _ in
            let popup = Popup(kind: .message, symbols: ["bell"], title: "Stand-up", canWait: true)
            island.expand(.notes)
            island.finishAnimation()
            island.show(popup)
            #expect(island.popup == nil, "it waits: the island is open")
            island.displays(asleep: true)
            #expect(!island.isOpen && island.popup == nil, "nobody would see it")
            island.displays(asleep: false)
            #expect(island.popup == popup)
        }
    }

    @MainActor @Test func thePermissionForTheKeysIsNotLookedUpWhileNobodyIsThere() {
        let host = FakeHost()
        let mac = host.services.scriptControls()
        mac.isTrusted = false
        let popups = SystemPopups(services: host.services, gate: host.gate) { host.show($0) }
        defer { popups.stop() }
        popups.follow(Config.parse("").0.popups)
        #expect(popups.looksForTrust)
        func say(_ away: Bool) { NotificationCenter.default.post(name: IslandController.awayChanged, object: nil, userInfo: ["away": away]) }
        say(true)
        #expect(!popups.looksForTrust)
        say(false)
        #expect(popups.looksForTrust)
    }

    private final class Watched: Panel {
        var told: [String] = []
        var draws = 0
        override func opened() { told.append("opened") }
        override func closed() { told.append("closed") }
        override func viewChanged() { told.append("\(host.away ? "away" : "there") \(host.onView ? "seen" : "unseen")") }
        override func draw(_ p: Painter, _ r: Rect) { draws += 1 }
    }

    @MainActor private func island(_ body: (IslandController, Watched) throws -> Void) rethrows {
        _ = NSApplication.shared
        let host = FakeHost(), makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Watched(id: .notes, host: $0) }]
        let island = IslandController(store: ConfigStore(gate: host.gate), services: host.services)
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.heedOnlyTests()
        island.start()
        island.finishAnimation()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        try body(island, island.panel(.notes) as! Watched)
    }

    @MainActor @Test func anOpenIslandClosesWhenTheDisplaysSleepOrTheMacIsLocked() {
        island { island, tab in
            island.expand(.notes)
            island.finishAnimation()
            // As macOS says it, with the real pointer kept far away.
            island.pointerOverride = NSPoint(x: -1000, y: -1000)
            island.e2ePointer = nil
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
            #expect(!island.isOpen && island.away && !island.onView)
            #expect(tab.told == ["opened", "closed", "away unseen"])
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
            #expect(!island.away && island.onView && tab.told.last == "there seen")
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
            #expect(island.away)
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
            #expect(!island.away)
            island.heedOnlyTests()
            island.finishAnimation()
            island.expand(.notes)
            island.finishAnimation()
            #expect(island.isOpen)
            island.lockedOverride = true
            island.lookAround(animated: false)
            #expect(!island.isOpen, "what it goes on measuring nobody sees")
        }
    }

    @MainActor @Test func aPausedIslandSaysSoToItsTabs() {
        island { island, tab in
            island.setPaused(true)
            island.setPaused(false)
            #expect(tab.told == ["there unseen", "there seen"])
            island.lookAround(animated: false)
            #expect(tab.told.count == 2, "told only when it changes")
        }
    }

    @MainActor @Test func anIslandThatHasArrivedIsNotDrawnOnceMore() {
        island { island, tab in
            island.window.alphaValue = 0
            island.expand(.notes)
            // (Without a run loop AppKit has made no layers yet; showing the window once makes them.)
            island.window.display()
            var before = tab.draws
            while island.animating {
                before = tab.draws
                island.tick()
            }
            #expect(tab.draws == before + 1, "once at its size, no longer as a picture")
            #expect(!island.ticking, "one more frame would draw it as it stands")
        }
    }

    /// (Not on the main thread: what waits there a moment would never have its turn.)
    @Test func aMenuBarThatMovesIsLookedAtOnlyWhenTheIslandCouldMakeRoom() {
        let host = FakeHost()
        let island = DispatchQueue.main.sync { () -> IslandController in
            _ = NSApplication.shared
            let island = IslandController(store: ConfigStore(gate: host.gate), services: host.services)
            island.heedOnlyTests()
            island.start()
            island.finishAnimation()
            island.takenOverride = nil
            return island
        }
        defer { DispatchQueue.main.sync { island.shutdown() } }
        func on(_ body: @escaping () -> Void = {}) -> Int { DispatchQueue.main.sync { body(); return island.menuBarLooks } }
        func moved() -> Int {
            _ = on { NotificationCenter.default.post(name: Screens.menuBarMoved, object: nil) }
            Thread.sleep(forTimeInterval: 0.5)
            return on()
        }
        let first = on()
        #expect(moved() == first + 1)
        #expect(on { island.setPaused(true) } == first + 1 && moved() == first + 1 && moved() == first + 1, "hidden, it makes no room")
        #expect(on { island.setPaused(false) } == first + 2, "back, it looks once")
    }

    // MARK: Asked once, kept or let go

    @Test func aPictureTooLargeToKeepIsReadOnceAndNotUnpacked() throws {
        final class Provider: NSObject, NSPasteboardItemDataProvider {
            var asked: [String] = []
            func pasteboard(_ board: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
                asked.append(type.rawValue)
                item.setData(Data(count: MacPasteboard.biggestPicture + 1), forType: type)
            }
        }
        let name = "dev.condu.test.\(UUID().uuidString)"
        setenv("CONDU_PASTEBOARD", name, 1)
        defer { unsetenv("CONDU_PASTEBOARD") }
        let ours = MacPasteboard(), other = NSPasteboard(name: NSPasteboard.Name(name)), provider = Provider()
        defer { other.releaseGlobally() }
        let item = NSPasteboardItem()
        item.setDataProvider(provider, forTypes: [.png, .tiff])
        other.clearContents()
        other.writeObjects([item])
        #expect(ours.read(pictures: true) == PasteboardContent(), "an answer: there is nothing to keep, nor to wait for")
        #expect(provider.asked == [NSPasteboard.PasteboardType.png.rawValue], "\(provider.asked)")
    }

    @Test func picturesStillWaitingWhenTheTabClosesAreNotOpenedAnyMore() {
        let host = FakeHost()
        let panel = ClipboardPanel(host: host), board = host.services.pasteboard as! FakeBoard
        panel.start()
        defer { panel.stop() }
        board.copy(PasteboardContent(png: ClipboardTab.png(400, 300, .red)))
        panel.look()
        let held = HeldWork(host)
        var opened = 0
        PictureTools.onOpen = { opened += 1 }
        defer { PictureTools.onOpen = nil }
        panel.opened()
        Draw.panel(panel, "clipboard/waiting")
        panel.closed()
        #expect(held.release() > 0 && opened == 0, "\(opened) opened for nobody")
        panel.opened()
        Draw.panel(panel, "clipboard/waiting")
        held.release()
        #expect(opened > 0)
        panel.closed()
    }

    @Test func thatASongHasNoLyricsIsAskedOnceButSilenceIsAskedAgain() {
        let net = FakeNet()
        let source = LyricsSource(net: net, work: Work.inline), song = TrackQuery(title: "Paper Boats", artist: "The Lanterns")
        net.answers = { $0.contains("/search") ? Data("[]".utf8) : nil }
        source.fetch(song) { #expect($0.isEmpty) }
        let once = net.asked.count
        #expect(once > 0)
        source.fetch(song) { #expect($0.isEmpty) }
        #expect(net.asked.count == once, "the service has said that there are none")
        net.answers = { _ in nil }
        let other = TrackQuery(title: "Low Tide", artist: "The Lanterns")
        source.fetch(other) { _ in }
        let silent = net.asked.count
        source.fetch(other) { _ in }
        #expect(net.asked.count > silent)
        // Half an answer is none: the first search found nothing, the one with cleaned names got no reply.
        let video = TrackQuery(title: "Low Tide (Official Video)", artist: "The Lanterns")
        net.answers = { $0.contains("Official") && $0.contains("/search") ? Data("[]".utf8) : nil }
        source.fetch(video) { _ in }
        let half = net.asked.count
        source.fetch(video) { _ in }
        #expect(net.asked.count > half)
    }

    @Test func openingQuickControlsListensToEachThingOnce() {
        final class Counting: PowerSource {
            var began = 0, ended = 0
            func battery() -> Battery? { nil }
            func watch(_ changed: @escaping (()) -> Void) -> Int { began += 1; return began }
            func unwatch(_ token: Int) { ended += 1 }
        }
        let host = FakeHost(), power = Counting()
        host.services.slots["power"] = power as PowerSource
        host.keep("controls.json", ["bluetooth": true])
        let panel = ControlsPanel(host: host)
        panel.opened()
        #expect(power.began == 1 && power.ended == 0, "\(power.began) times")
        #expect((panel.debugState()["watching"] as? [String])?.sorted() == ["audio", "bluetooth", "power", "wifi"])
        panel.closed()
        #expect(power.ended == 1)
    }

    @Test func theUsersOwnWallpaperIsOpenedOnlyWhenItIsAnother() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeNet(WallpapersTab.services)
        let folder = host.gate.home.appendingPathComponent("Pictures"), url = folder.appendingPathComponent("own.jpg")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try landscapeJPEG(640, 360, hue: 280, seed: 4).write(to: url)
        host.desk.shown = [DeskSlot(screen: "1", path: url.path, scaling: 3, clipping: false)]
        var cards: [NSImage] = []
        let jobs = WallpaperJobs(host: host, wanted: { nil }) { if case .card(.yours, let image) = $0 { cards.append(image) } }
        for _ in 0..<3 { jobs.look(.calm, refresh: false) }
        #expect(cards.count == 3 && cards[0] === cards[1] && cards[1] === cards[2])
        // Written anew in the same place it is another.
        try landscapeJPEG(640, 360, hue: 20, seed: 9).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: url.path)
        jobs.look(.calm, refresh: false)
        #expect(cards.count == 4 && cards[3] !== cards[2])
    }
}
