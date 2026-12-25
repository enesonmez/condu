import Foundation
import Testing
@testable import ConduCore

private func app(_ name: String) -> FrontApp {
    FrontApp(name: name, path: "/Applications/\(name).app")
}

@Suite struct ScreenLogTests {
    @Test func timesAddUpPerDayAndOverTheWeek() {
        var l = ScreenLog()
        l.add(day: 100, app("a"), ms: 5)
        l.add(day: 101, app("b"), ms: 7)
        l.add(day: 101, app("a"), ms: 1)
        l.add(day: 101, app("a"), ms: 1)
        #expect(l.apps(101...101) == [AppUse(name: "b", front: 7, behind: 0), AppUse(name: "a", front: 2, behind: 0)])
        #expect(l.total(101...101) == 9)
        #expect(l.total(ScreenTime.week(101)) == 14)
        #expect(l.total(99...99) == 0)
        #expect(l.apps(ScreenTime.week(101)).first == AppUse(name: "a", front: 7, behind: 0))
    }

    @Test func timeBehindOthersIsToldApart() {
        var l = ScreenLog()
        l.add(day: 100, app("game"), ms: 50)
        l.add(day: 100, app("chat"), ms: 1)
        l.addBehind(day: 100, "chat", ms: 50)
        l.addBehind(day: 101, "chat", ms: 9)
        #expect(l.apps(100...100)[1] == AppUse(name: "chat", front: 1, behind: 50))
        #expect(l.apps(101...101) == [AppUse(name: "chat", front: 0, behind: 9)])
        // It isn't time of one's own.
        #expect(l.total(ScreenTime.week(101)) == 51)
        #expect(l.usedDays(ScreenTime.week(101)) == 1)
        for d in 102..<140 { l.addBehind(day: d, "chat", ms: 1) }
        #expect(l.behind.count == ScreenTime.kept)
    }

    @Test func theOldestDaysAndTheirAppsAreForgotten() {
        var l = ScreenLog()
        l.add(day: 100, app("old"), ms: 5)
        for d in 101...(100 + ScreenTime.kept) { l.add(day: d, app("new"), ms: 5) }
        #expect(l.days.count == ScreenTime.kept)
        #expect(l.path(of: "old") == nil)
        #expect(l.path(of: "new") == "/Applications/new.app")
        #expect(l.usedDays(ScreenTime.week(114)) == ScreenTime.days)
        #expect(l.total(ScreenTime.week(114)) == 35)
    }

    @Test func aWrongDateForAWhileCostsNothing() {
        var l = ScreenLog()
        for d in 100..<107 { l.add(day: d, app("a"), ms: 5) }
        l.add(day: 1, app("a"), ms: 5)
        l.add(day: 9000, app("a"), ms: 5)
        #expect(l.total(ScreenTime.week(106)) == 35)
        // And those days are the first to go.
        for d in 107..<113 { l.add(day: d, app("a"), ms: 5) }
        #expect(l.days[9000] == nil && l.days[100] != nil)
    }

    @Test func theKeptFileReadsBack() throws {
        var l = ScreenLog()
        l.add(day: 100, app("a"), ms: 5)
        l.addBehind(day: 100, "a", ms: 2)
        let data = try JSONEncoder().encode(l)
        #expect(try JSONDecoder().decode(ScreenLog.self, from: data) == l)
        #expect(try JSONDecoder().decode(ScreenLog.self, from: Data("{}".utf8)) == ScreenLog())
        #expect(ScreenLog().isEmpty && !l.isEmpty)
    }

    @Test func timesAreShort() {
        func t(_ m: Int) -> String { ScreenTime.timeText(m * 60_000) }
        #expect([t(0), ScreenTime.timeText(5), t(12), t(60), t(125)] == ["0 min", "under 1 min", "12 min", "1 h", "2 h 5 min"])
    }

    @Test func theSpanSinceTheLastLookGoesToTheAppThatWasInFront() {
        var c = ScreenCounter()
        let editor = app("Editor"), browser = app("Browser")
        c.look(nowMs: 0, today: 100, front: editor, running: ["Editor", "Browser"], idleMs: 0, playing: false)
        #expect(c.log.isEmpty, "the first look only notes who is in front")
        c.look(nowMs: 15_000, today: 100, front: browser, running: nil, idleMs: 0, playing: false)
        c.look(nowMs: 30_000, today: 100, front: browser, running: nil, idleMs: 0, playing: false)
        #expect(c.log.apps(100...100) == [AppUse(name: "Browser", front: 15_000, behind: 0), AppUse(name: "Editor", front: 15_000, behind: 0)])
        #expect(c.dirty)
        // Now both were in front once, so the one behind is counted as running behind.
        c.look(nowMs: 45_000, today: 100, front: browser, running: ["Editor", "Browser", "Daemon"], idleMs: 0, playing: false)
        c.look(nowMs: 60_000, today: 100, front: browser, running: nil, idleMs: 0, playing: false)
        #expect(c.log.apps(100...100).first { $0.name == "Editor" }?.behind == 30_000, "from the look that found it running")
        #expect(c.log.apps(100...100).contains { $0.name == "Daemon" } == false, "what was never in front is not an app here")
    }

    @Test func sleepAndAnEmptyChairAreNotCounted() {
        var c = ScreenCounter()
        let editor = app("Editor")
        c.look(nowMs: 0, today: 100, front: editor, running: nil, idleMs: 0, playing: false)
        // Ten minutes later: the Mac slept in between.
        c.look(nowMs: 600_000, today: 100, front: editor, running: nil, idleMs: 0, playing: false)
        #expect(c.log.isEmpty)
        // Nobody touched anything for three minutes.
        c.look(nowMs: 615_000, today: 100, front: editor, running: nil, idleMs: 180_000, playing: false)
        #expect(c.log.isEmpty)
        // Unless a film plays.
        c.look(nowMs: 630_000, today: 100, front: editor, running: nil, idleMs: 180_000, playing: true)
        #expect(c.log.total(100...100) == 15_000)
        // After a pause (screen off) the next span is nobody's, and no app in front counts for nothing.
        c.pause()
        c.look(nowMs: 640_000, today: 100, front: editor, running: nil, idleMs: 0, playing: false)
        c.look(nowMs: 650_000, today: 100, front: nil, running: nil, idleMs: 0, playing: false)
        c.look(nowMs: 660_000, today: 100, front: nil, running: nil, idleMs: 0, playing: false)
        #expect(c.log.total(100...100) == 25_000)
        #expect(ScreenTime.present(idleMs: 119_000, playing: false) && !ScreenTime.present(idleMs: 120_000, playing: false))
    }

    @Test func theAppsBehindAreAskedForOnlyEverySoOften() {
        var c = ScreenCounter()
        var asked = 0
        for i in 0..<12 {
            if c.wantsRunning { asked += 1 }
            c.look(nowMs: i * 15_000, today: 100, front: app("a"), running: nil, idleMs: 0, playing: false)
        }
        #expect(asked == 3)
        c.clear()
        #expect(c.log.isEmpty && c.dirty)
    }
}

@Suite struct TaskLogicTests {
    private func p(_ pid: Int, _ path: String, cpu: UInt64, mem: UInt64, started: Int = 1) -> ProcSample {
        ProcSample(pid: pid, started: started, path: path, cpuNs: cpu, memory: mem)
    }

    @Test func theShareOfTheMacIsDividedByItsProcessors() {
        #expect(TaskLogic.cpuPercent(before: 0, now: 1_000_000_000, elapsedNs: 1_000_000_000, cpus: 4) == 25)
        #expect(TaskLogic.cpuPercent(before: 500, now: 100, elapsedNs: 1_000_000_000, cpus: 4) == 0, "a counter that started again")
        #expect(TaskLogic.cpuPercent(before: 0, now: 100, elapsedNs: 0, cpus: 4) == 0)
        #expect(TaskLogic.cpuPercent(before: 0, now: 9_900_000_000, elapsedNs: 1_000_000_000, cpus: 1) == 100)
    }

    @Test func macOSIsAskedAboutTheAppsOnlyWhenTheyChangeOrAfterAWhile() {
        let apps: Set = ["/Applications/Browser.app", "/Applications/Notes.app"]
        #expect(!TaskLogic.asksNames(apps: apps, asked: apps, sinceNs: 1_000_000_000))
        #expect(TaskLogic.asksNames(apps: apps.union(["/Applications/Music.app"]), asked: apps, sinceNs: 1_000_000_000), "one was opened")
        #expect(TaskLogic.asksNames(apps: ["/Applications/Notes.app"], asked: apps, sinceNs: 1_000_000_000), "one was quit")
        #expect(TaskLogic.asksNames(apps: apps, asked: apps, sinceNs: TaskLogic.namesEveryNs), "an app may have come to the Dock since")
        #expect(TaskLogic.asksNames(apps: apps, asked: [], sinceNs: 0), "never asked")
    }

    @Test func anAppsHelpersAreCountedWithIt() {
        let browser = "/Applications/Browser.app"
        #expect(TaskLogic.appFolder("\(browser)/Contents/MacOS/Browser") == browser)
        #expect(TaskLogic.appFolder("\(browser)/Contents/Frameworks/Helper.app/Contents/MacOS/Helper") == browser)
        #expect(TaskLogic.appFolder("/usr/libexec/some-daemon") == nil)
        #expect(TaskLogic.fallbackName(browser) == "Browser")
        #expect(TaskLogic.fallbackName("/usr/libexec/some-daemon") == "some-daemon")
        let before = [ProcID(pid: 1, started: 1): UInt64(0), ProcID(pid: 2, started: 1): UInt64(0)]
        let now = [p(1, "\(browser)/Contents/MacOS/Browser", cpu: 500_000_000, mem: 100),
                   p(2, "\(browser)/Contents/Frameworks/Helper.app/Contents/MacOS/Helper", cpu: 500_000_000, mem: 50),
                   p(3, "/usr/libexec/some-daemon", cpu: 9, mem: 7), p(4, "", cpu: 9, mem: 7)]
        let rows = TaskLogic.group(before: before, now: now, elapsedNs: 1_000_000_000, cpus: 2, names: [browser: "Web Browser"])
        #expect(rows.count == 2)
        let row = rows.first { $0.isApp }
        #expect(row?.name == "Web Browser")
        #expect(row?.memory == 150)
        #expect(row?.pids.sorted() == [1, 2])
        #expect(row?.cpu == 50)
        #expect(rows.first { !$0.isApp }?.cpu == 0, "one that wasn't there at the sample before counts as nothing the first time")
    }

    @Test func aPidGivenToAnotherProcessIsNotTheSameOne() {
        let before = [ProcID(pid: 1, started: 1): UInt64(900)]
        let rows = TaskLogic.group(before: before, now: [p(1, "/bin/x", cpu: 1000, mem: 1, started: 2)], elapsedNs: 1000, cpus: 1)
        #expect(rows.first?.cpu == 0)
    }

    private func row(_ name: String, cpu: Double, mem: UInt64, app: Bool = true) -> TaskRow {
        TaskRow(key: "/Applications/\(name).app", name: name, pids: [1], cpu: cpu, memory: mem, isApp: app)
    }

    @Test func theListIsOrderedByProcessorOrMemory() {
        let rows = [row("a", cpu: 1, mem: 300), row("b", cpu: 9, mem: 100), row("c", cpu: 1, mem: 500)]
        #expect(TaskLogic.top(rows, by: .cpu).map(\.name) == ["b", "c", "a"])
        #expect(TaskLogic.top(rows, by: .memory).map(\.name) == ["c", "a", "b"])
        #expect(TaskLogic.top(rows, by: .memory, 2).count == 2)
    }

    @Test func typingFindsAnAppByItsStartAWordOrItsLetters() {
        #expect(TaskLogic.matchScore("Web Browser", "web") == 0)
        #expect(TaskLogic.matchScore("Web Browser", "bro") == 1)
        #expect(TaskLogic.matchScore("Web Browser", "rows") == 2)
        #expect(TaskLogic.matchScore("Web Browser", "wbr") == 3)
        #expect(TaskLogic.matchScore("Web Browser", "xyz") == nil)
        let rows = [row("Notes", cpu: 0, mem: 10), row("Web Browser", cpu: 0, mem: 900), row("Browser Tools", cpu: 0, mem: 20)]
        #expect(TaskLogic.find(rows, "bro").map(\.name) == ["Browser Tools", "Web Browser"])
        #expect(TaskLogic.find(rows, "o").map(\.name) == ["Web Browser", "Browser Tools", "Notes"], "equal matches: the bigger first")
        #expect(TaskLogic.find(rows, "zzz").isEmpty && TaskLogic.find(rows, "  ").isEmpty)
    }

    @Test func sizesAndRatesAreShort() {
        #expect(TaskLogic.memoryText(512 * 1024 * 1024) == "512 MB")
        #expect(TaskLogic.memoryText(1536 * 1024 * 1024) == "1.5 GB")
        #expect(TaskLogic.rateText(12 * 1024) == "12 KB/s")
        #expect(TaskLogic.rateText(1536 * 1024) == "1.5 MB/s")
        #expect(TaskLogic.delta(10, 25) == 15)
        #expect(TaskLogic.delta(25, 10) == 0)
    }

    @Test func aGraphSpansItsTileFromTheFirstReading() {
        var h = History()
        h.push(50)
        #expect(h.points(floor: 100).count == TaskLogic.history)
        #expect(h.points(floor: 100).allSatisfy { $0 == 0.5 })
        for _ in 0..<100 { h.push(200) }
        #expect(h.points(floor: 100).count == TaskLogic.history)
        #expect(h.points(floor: 100).last == 1)
        #expect(History().points(floor: 0).isEmpty)
    }

    @Test func anAppIsAskedToQuitFirstAndForcedOnlyAfterASecondYes() {
        var s = EndState.idle
        s = s.step(.request("/Applications/Notes.app"), nowMs: 0)
        #expect(s == .confirm(key: "/Applications/Notes.app"))
        #expect(s.step(.force, nowMs: 0) == s, "no force without asking politely first")
        s = s.step(.confirm, nowMs: 1000)
        #expect(s == .closing(key: "/Applications/Notes.app", sinceMs: 1000))
        #expect(s.step(.tick, nowMs: 3900) == s)
        s = s.step(.tick, nowMs: 4000)
        #expect(s == .offerForce(key: "/Applications/Notes.app"))
        #expect(s.target == "/Applications/Notes.app")
        s = s.step(.force, nowMs: 5000)
        #expect(s == .closing(key: "/Applications/Notes.app", sinceMs: 5000))
        s = s.step(.allExited, nowMs: 5100)
        #expect(s == .done && s.target == nil)
        #expect(s.step(.tick, nowMs: 5200) == .idle)
        #expect(EndState.confirm(key: "x").step(.cancel, nowMs: 0) == .idle)
        #expect(EndState.offerForce(key: "x").step(.request("y"), nowMs: 0) == .confirm(key: "y"))
        #expect(EndState.idle.step(.allExited, nowMs: 0) == .idle)
    }
}

@Suite struct NoticesTests {
    private func n(_ id: Int, _ app: String, _ at: Double) -> Notice {
        Notice(id: id, appID: "com.example.\(app.lowercased())", app: app, title: "t\(id)", body: "", at: at)
    }

    @Test func aNoticeIsNewOnlyOnce() {
        var s = NoticeStore()
        let first = s.upsert(n(1, "Mail", 10))
        let again = s.upsert(n(1, "Mail", 10))
        #expect(first && !again)
        #expect(s.items.count == 1)
    }

    @Test func theyAreGroupedByAppNewestFirst() {
        var s = NoticeStore()
        for x in [n(1, "Mail", 10), n(2, "Chat", 30), n(3, "Mail", 20), n(4, "Chat", 5)] { s.upsert(x) }
        let g = s.grouped()
        #expect(g.map(\.app) == ["Chat", "Mail"])
        #expect(g[0].items.map(\.id) == [2, 4])
        #expect(g[1].items.map(\.id) == [3, 1])
    }

    @Test func closingOneTakesItOffTheListAndItStaysOff() {
        var s = NoticeStore()
        _ = s.sync([n(1, "Mail", 10), n(2, "Chat", 30)])
        s.close(1)
        #expect(s.items.map(\.id) == [2])
        // The centre still holds it: it does not come back.
        #expect(s.sync([n(1, "Mail", 10), n(2, "Chat", 30)]).isEmpty)
        #expect(s.items.map(\.id) == [2])
        // Dismissed in the centre itself: gone here too, and forgotten.
        let fresh = s.sync([n(3, "Chat", 40)])
        #expect(fresh.map(\.id) == [3])
        #expect(s.items.map(\.id) == [3])
        #expect(s.closed.isEmpty)
        s.closeAll()
        #expect(s.items.isEmpty && s.closed == [3: 40])
    }

    @Test func aClosedOneStaysClosedFromAKeptListButANewOneWithItsNumberShows() {
        var s = NoticeStore(closed: [1: 10])
        #expect(s.sync([n(1, "Mail", 10), n(2, "Chat", 30)]).map(\.id) == [2])
        // The centre gave the number again, to one that came later.
        #expect(s.sync([n(1, "Mail", 50), n(2, "Chat", 30)]).map(\.id) == [1])
        #expect(s.closed.isEmpty)
    }

    @Test func whatTheCentreCanNoLongerShowGoesButWhichWereClosedIsKept() {
        var s = NoticeStore()
        _ = s.sync([n(1, "Mail", 10), n(2, "Chat", 30)])
        s.close(1)
        s.markUnseen([2])
        s.dropCentre()
        #expect(s.items.isEmpty && s.unseen.isEmpty)
        #expect(s.sync([n(1, "Mail", 10), n(2, "Chat", 30)]).map(\.id) == [2], "readable again: the closed one stays closed")
    }

    @Test func theUnseenAreCountedOnlyWhileListed() {
        var s = NoticeStore()
        _ = s.sync([n(1, "Mail", 10), n(2, "Chat", 30), n(3, "Chat", 40)])
        s.upsert(Notice(id: -1, appID: "dev.condu.mac", app: "Condu", title: "Tea", body: "", at: 50))
        s.markUnseen([1, 2, 3, -1, 9])
        #expect(s.unseen == [1, 2, 3, -1], "one that is not listed is not counted")
        // Read in its app: the centre no longer holds it.
        _ = s.sync([n(2, "Chat", 30), n(3, "Chat", 40)])
        #expect(s.unseen == [2, 3, -1])
        s.close(3)
        s.close(-1)
        #expect(s.unseen == [2])
        s.seeAll()
        #expect(s.unseen.isEmpty)
        s.markUnseen([2])
        s.closeAll()
        #expect(s.unseen.isEmpty)
    }

    @Test func condusOwnNoticesStayWhenTheCentreIsReadAgain() {
        var s = NoticeStore()
        s.upsert(Notice(id: -1, appID: "dev.condu.mac", app: "Condu", title: "Tea", body: "", at: 50))
        _ = s.sync([n(7, "Mail", 10)])
        _ = s.sync([])
        #expect(s.items.map(\.id) == [-1])
    }

    @Test func condusOwnNoticesAreKeptUpToTheLimitOldestFirstAndTheCentresAreLeftAlone() {
        var s = NoticeStore()
        _ = s.sync([n(7, "Mail", 10)])
        for i in 1...(Notices.most + 5) {
            s.upsert(Notice(id: -i, appID: "dev.condu.mac", app: "Condu", title: "t", body: "", at: Double(100 + i)))
        }
        let own = s.items.filter { $0.id < 0 }
        #expect(own.count == Notices.most)
        #expect(!own.contains { $0.id >= -5 }, "the five oldest are gone")
        #expect(own.contains { $0.id == -(Notices.most + 5) }, "the newest stays")
        #expect(s.items.contains { $0.id == 7 })
    }

    @Test func onlyWhatIsNewAfterTheFirstLookPopsUpAndNotFromMutedApps() {
        let fresh = [n(1, "Mail", 10), n(2, "Chat", 30)]
        #expect(Notices.popups(fresh, muted: [], primed: false).isEmpty, "what was there at the start isn't news")
        #expect(Notices.popups(fresh, muted: ["chat"], primed: true).map(\.id) == [1])
        #expect(Notices.muted(["Mail"], with: "mail") == ["Mail"])
        #expect(Notices.muted(["Mail"], with: "Chat") == ["Mail", "Chat"])
    }

    @Test func aRecordOfTheCentreIsReadWithItsTitleSubtitleAndBody() {
        let name: (String) -> String = { $0 == "com.example.chat" ? "Chat" : Notices.fallbackName($0) }
        let full = Notices.read(id: 5, appID: "com.example.chat", data: ["app": "com.example.chat", "date": 700_000_000.0,
                                                                         "req": ["titl": "Sam", "subt": "Lunch?", "body": "At one?"]],
                                delivered: 700_000_100, appName: name)
        #expect(full == Notice(id: 5, appID: "com.example.chat", app: "Chat", title: "Sam", body: "Lunch?\nAt one?", at: 700_000_100 + 978_307_200))
        let onlyBody = Notices.read(id: 6, appID: "com.example.tool", data: ["req": ["body": ["Done", "x"]], "date": 1.0], delivered: nil, appName: name)
        #expect(onlyBody?.title == "" && onlyBody?.body == "Done" && onlyBody?.app == "Tool")
        #expect(onlyBody?.at == 978_307_201)
        let sub = Notices.read(id: 7, appID: "a.b", data: ["req": ["subt": "Only this"]], delivered: 0, appName: name)
        #expect(sub?.title == "Only this" && sub?.body == "")
        let odd = Notices.read(id: 7, appID: "a.b", data: ["req": ["titl": "x"], "date": Double.infinity], delivered: 1e300, appName: name)
        #expect(odd?.at == sub?.at, "a date no calendar has is none")
        #expect(Notices.read(id: 8, appID: "a.b", data: ["req": [:]], delivered: 0, appName: name) == nil)
        #expect(Notices.read(id: 9, appID: "a.b", data: [:], delivered: 0, appName: name) == nil)
        for pad in ["\u{200C}\u{00A0}", "\u{034F}\u{200C}\u{00AD} ", "\u{034F} ", "\u{FEFF}", "\u{200B}", "\n\n  "] {
            let mail = Notices.read(id: 11, appID: "a.b", data: ["req": ["titl": "Photos", "body": "Your day\(String(repeating: pad, count: 300))See it"]],
                                    delivered: 0, appName: name)
            #expect(mail?.body == "Your day See it", "filled up with \(pad.unicodeScalars.map { String($0.value, radix: 16) })")
        }
        let joined = "👨\u{200D}👩\u{200D}👧 می\u{200C}خواهم\nnext"
        #expect(Notices.read(id: 12, appID: "a.b", data: ["req": ["body": joined]], delivered: 0, appName: name)?.body == joined, "what joins letters stays")
        let long = Notices.read(id: 10, appID: "a.b", data: ["req": ["titl": String(repeating: "t", count: 900), "body": String(repeating: "b", count: 5000)]],
                                delivered: 0, appName: name)
        #expect(long?.title.count == 200 && long?.body.count == 300)
        #expect(Notices.fallbackName("com.example.photos") == "Photos")
    }
}

@Suite struct MusicLogicTests {
    private func track(_ player: MusicPlayer = .music, playing: Bool = true, at: Int = 0, pos: Int = 0, length: Int = 200_000, title: String = "June") -> Track {
        var t = Track(player: player)
        t.title = title
        t.artist = "Ada"
        t.album = "Months"
        t.durationMs = length
        t.positionMs = pos
        t.playing = playing
        t.updatedAtMs = at
        t.heardAtMs = at
        return t
    }

    @Test func playbackMovesOnWhilePlayingAndStandsStillWhilePaused() {
        #expect(MusicLogic.position(track(at: 1000, pos: 5000), nowMs: 4000) == 8000)
        #expect(MusicLogic.position(track(playing: false, at: 1000, pos: 5000), nowMs: 4000) == 5000)
        #expect(MusicLogic.position(track(at: 0, pos: 199_000), nowMs: 60_000) == 200_000, "never past the end")
        #expect(MusicLogic.position(track(at: 5000, pos: 100), nowMs: 1000) == 100, "a clock that went back counts as no time")
        #expect(MusicLogic.position(track(at: 0, pos: 100, length: 0), nowMs: 500) == 600)
    }

    @Test func aLateReportDoesNotMakeTheTimeTickBack() {
        #expect(MusicLogic.steady(lastShown: 10_000, estimate: 9200, playing: true) == 10_000)
        #expect(MusicLogic.steady(lastShown: 10_000, estimate: 5000, playing: true) == 5000, "a real seek moves at once")
        #expect(MusicLogic.steady(lastShown: 10_000, estimate: 9200, playing: false) == 9200)
        #expect(MusicLogic.steady(lastShown: nil, estimate: 9200, playing: true) == 9200)
        #expect(MusicLogic.steady(lastShown: 10_000, estimate: 12_000, playing: true) == 12_000)
    }

    @Test func timesAreWrittenAsOnAPlayer() {
        #expect(MusicLogic.timeText(0) == "0:00")
        #expect(MusicLogic.timeText(185_900) == "3:05")
        #expect(MusicLogic.timeText(3_729_000) == "1:02:09")
        #expect(MusicLogic.timeText(-5) == "0:00")
        #expect(MusicLogic.leftMs(duration: 200_000, shown: 185_900) == 15_000)
        #expect(MusicLogic.leftMs(duration: 200_000, shown: 250_000) == 0)
    }

    @Test func thePlayerTheUserChoseIsShownElseTheOneThatPlays() {
        let m = track(.music, playing: false, at: 900), s = track(.spotify, playing: true, at: 100)
        #expect(MusicLogic.pick([m, s], preferred: "auto")?.player == .spotify)
        #expect(MusicLogic.pick([m, s], preferred: "music")?.player == .music)
        #expect(MusicLogic.pick([s], preferred: "music")?.player == .spotify, "not open: the usual rule picks")
        let p1 = track(.music, playing: false, at: 900), p2 = track(.spotify, playing: false, at: 100)
        #expect(MusicLogic.pick([p1, p2], preferred: "auto")?.player == .music, "both paused: the one heard from last")
        #expect(MusicLogic.pick([], preferred: "auto") == nil)
    }

    @Test func aPlayersNoticeIsRead() {
        let music = MusicLogic.read(notice: ["Player State": "Playing", "Name": "June", "Artist": "Ada", "Album": "Months", "Total Time": 200_000], from: .music, nowMs: 50)
        #expect(music?.title == "June" && music?.artist == "Ada" && music?.durationMs == 200_000 && music?.playing == true && music?.updatedAtMs == 50)
        let spotify = MusicLogic.read(notice: ["Player State": "Paused", "Name": "July", "Artist": "Ada", "Duration": 180_000, "Playback Position": 12.5],
                                      from: .spotify, nowMs: 50)
        #expect(spotify?.playing == false && spotify?.positionMs == 12_500 && spotify?.durationMs == 180_000)
        #expect(MusicLogic.read(notice: ["Player State": "Stopped", "Name": "June"], from: .music, nowMs: 0) == nil)
        #expect(MusicLogic.read(notice: [:], from: .music, nowMs: 0) == nil)
        #expect(MusicLogic.read(notice: ["Player State": "Playing"], from: .music, nowMs: 0) == nil, "nothing to name")
    }

    @Test func aPlayersOwnAnswerIsReadWhateverTheMacsNumbersLookLike() {
        let music = MusicLogic.read(answer: ["playing", 12.5, 200.0, 60, "June", "Ada", "Months"], from: .music, nowMs: 9)
        #expect(music?.positionMs == 12_500 && music?.durationMs == 200_000 && music?.volume == 60 && music?.playing == true)
        // Where a comma is the decimal sign, a number may come as words.
        let comma = MusicLogic.read(answer: ["paused", "12,5", "200,0", "60", "June", "Ada", "Months"], from: .music, nowMs: 9)
        #expect(comma?.positionMs == 12_500 && comma?.playing == false)
        let spotify = MusicLogic.read(answer: ["playing", 3.0, 180_000, 100, "July", "Ada", "Months", "https://i.scdn.co/image/abc"], from: .spotify, nowMs: 9)
        #expect(spotify?.durationMs == 180_000 && spotify?.artAddress == "https://i.scdn.co/image/abc")
        #expect(MusicLogic.read(answer: ["playing", 3.0, 180_000, 100, "July", "Ada", "Months", "http://elsewhere/x"], from: .spotify, nowMs: 9)?.artAddress == "")
        for odd in ["inf", "nan", "1e300", "-1e300"] {
            let t = MusicLogic.read(answer: ["playing", odd, odd, odd, "June", "Ada", "Months"], from: .music, nowMs: 9)
            #expect(t?.title == "June" && t?.positionMs == 0 && t?.durationMs == 0 && t?.volume == nil, "\(odd)")
        }
        let notice: [String: Any] = ["Player State": "Playing", "Name": "July", "Duration": Double.infinity, "Playback Position": 1e300]
        #expect(MusicLogic.read(notice: notice, from: .spotify, nowMs: 9)?.positionMs == 0)
        #expect(MusicLogic.read(answer: ["stopped"], from: .music, nowMs: 0) == nil)
        #expect(MusicLogic.read(answer: [], from: .music, nowMs: 0) == nil)
    }

    @Test func aNoticeAboutTheSameSongKeepsWhatWasKnownOfIt() {
        var old = track(at: 0, pos: 30_000)
        old.volume = 70
        old.artAddress = "https://i.scdn.co/image/abc"
        let fresh = track(playing: false, at: 10_000, pos: 0)
        let merged = MusicLogic.merged(fresh, over: old, nowMs: 10_000)
        #expect(merged.positionMs == 40_000, "Music's notice doesn't say where it is: carried on from before")
        #expect(merged.volume == 70 && merged.artAddress == "https://i.scdn.co/image/abc" && merged.playing == false)
        let other = MusicLogic.merged(track(title: "July"), over: old, nowMs: 10_000)
        #expect(other.positionMs == 0 && other.volume == nil, "another song starts from nothing")
    }

    @Test func aButtonShowsItsEffectAtOnce() {
        let t = track(at: 0, pos: 10_000)
        #expect(MusicLogic.after(.playPause, t, nowMs: 2000).playing == false)
        #expect(MusicLogic.after(.playPause, t, nowMs: 2000).positionMs == 12_000)
        #expect(MusicLogic.after(.seek(90), t, nowMs: 2000).positionMs == 90_000)
        #expect(MusicLogic.after(.seek(9000), t, nowMs: 2000).positionMs == 200_000)
        #expect(MusicLogic.after(.volume(140), t, nowMs: 2000).volume == 100)
        #expect(MusicLogic.after(.previous, t, nowMs: 2000).positionMs == 0, "back starts the song again")
        #expect(MusicLogic.after(.previous, track(at: 0, pos: 500), nowMs: 1000).positionMs == 1500)
    }

    @Test func whatIsSaidToAPlayerNamesItByItsIdentifierAndNeverWaitsLong() {
        for player in MusicPlayer.allCases {
            for c in [MusicCommand.playPause, .next, .previous, .seek(12.34), .volume(250)] {
                let s = MusicLogic.script(c, for: player)
                #expect(s.contains("application id \"\(player.bundleID)\"") && s.contains("with timeout of 2 seconds"))
            }
        }
        #expect(MusicLogic.script(.seek(12.34), for: .music).contains("set player position to 12.3"))
        #expect(MusicLogic.script(.volume(250), for: .spotify).contains("set sound volume to 100"))
    }

    @Test func aCoverIsFetchedOnlyFromSpotifysOwnPictureHosts() {
        #expect(MusicLogic.artAllowed("https://i.scdn.co/image/ab67616d0000b273"))
        #expect(MusicLogic.artAllowed("https://image-cdn-ak.spotifycdn.com/image/x"))
        for bad in ["http://i.scdn.co/image/x", "https://example.com/i.scdn.co/x", "https://scdn.co.evil.example/x", "file:///x", ""] {
            #expect(!MusicLogic.artAllowed(bad), "\(bad)")
        }
    }

    @Test func theBarsMoveAndRepeatWithoutAJump() {
        #expect(MusicLogic.bars(at: nil) == [0.55, 1, 0.75])
        for phase in stride(from: 0.0, to: 7, by: 0.3) {
            #expect(MusicLogic.bars(at: phase).allSatisfy { $0 >= 0.25 && $0 <= 1 })
        }
        #expect(MusicLogic.bars(at: 0.4) != MusicLogic.bars(at: 1.1))
        for (a, b) in zip(MusicLogic.bars(at: 0.2), MusicLogic.bars(at: 0.2 + MusicLogic.barsRound)) { #expect(abs(a - b) < 0.0001) }
    }
}

@Suite struct ControlsLogicTests {
    @Test func theTilesSayWhatTheMacSays() {
        var s = ControlsState()
        var tiles = ControlsLogic.tiles(s)
        #expect(tiles.map(\.id) == ControlTileID.allCases)
        #expect(tiles.allSatisfy { !$0.on })
        #expect(tiles.first { $0.id == .wifi }?.label == "Wi-Fi")
        #expect(tiles.first { $0.id == .mic }?.kind == .settings, "no microphone: nothing to switch")
        #expect(tiles.first { $0.id == .battery }?.detail == "No battery")
        s.wifiOn = true
        s.wifiJoined = true
        let nameless = ControlsLogic.tiles(s).first { $0.id == .wifi }
        #expect(nameless?.label == "Wi-Fi" && nameless?.detail == "Connected", "joined, though macOS doesn't tell the name")
        s.wifiName = "Harbour Guest"
        s.bluetoothOn = true
        s.bluetoothConnected = ["Headphones"]
        s.dark = true
        s.micMuted = false
        s.battery = Battery(percent: 64, charging: true, pluggedIn: true)
        tiles = ControlsLogic.tiles(s)
        let wifi = tiles.first { $0.id == .wifi }
        #expect(wifi?.label == "Harbour Guest" && wifi?.plain == true && wifi?.on == true && wifi?.kind == .list)
        #expect(tiles.first { $0.id == .bluetooth }?.label == "Headphones")
        #expect(tiles.first { $0.id == .dark }?.on == true)
        #expect(tiles.first { $0.id == .mic }?.on == true)
        #expect(tiles.first { $0.id == .battery }?.detail == "64% · charging")
        // What macOS has no public switch for opens its page of System Settings.
        for id in [ControlTileID.nightShift, .focus, .display, .battery] { #expect(tiles.first { $0.id == id }?.kind == .settings) }
        s.wifiOn = false
        s.bluetoothConnected = ["Headphones", "Keyboard"]
        s.micMuted = true
        tiles = ControlsLogic.tiles(s)
        #expect(tiles.first { $0.id == .wifi }?.label == "Wi-Fi", "off: no network's name")
        #expect(tiles.first { $0.id == .wifi }?.detail == "Off")
        #expect(tiles.first { $0.id == .bluetooth }?.label == "Bluetooth" && tiles.first { $0.id == .bluetooth }?.detail == "2")
        #expect(tiles.first { $0.id == .mic }?.on == false)
    }

    @Test func sixteenPressesOfAVolumeKeyGoFromSilentToFull() {
        var level = 0.0
        for _ in 0..<16 { level = ControlsLogic.stepped(level, up: true) }
        #expect(level == 1)
        #expect(ControlsLogic.stepped(1, up: true) == 1)
        #expect(ControlsLogic.stepped(0, up: false) == 0)
        #expect(ControlsLogic.stepped(0.5, up: false) == 0.4375)
        // A level set by a slider lands on a whole step with the next press.
        #expect(ControlsLogic.stepped(0.53, up: true) == 0.5625)
        #expect(ControlsLogic.stepped(0.5, up: true, fine: true) == 0.515625)
        #expect(ControlsLogic.percent(0.4375) == "44%")
        #expect(ControlsLogic.speaker(0.5, muted: true) == ["speaker.slash.fill"])
        #expect(ControlsLogic.speaker(0, muted: false) == ["speaker.slash.fill"])
        #expect(ControlsLogic.speaker(0.2, muted: false).first == "speaker.wave.1.fill")
        #expect(ControlsLogic.speaker(0.9, muted: false).first == "speaker.wave.3.fill")
    }

    @Test func networksAreListedOnceEachTheConnectedOneFirst() {
        let found = [WifiNetwork(name: "Cafe", signal: -70, secured: false), WifiNetwork(name: "Harbour Guest", signal: -80, secured: true),
                     WifiNetwork(name: "Cafe", signal: -50, secured: false), WifiNetwork(name: "", signal: -30, secured: true),
                     WifiNetwork(name: "Library", signal: -60, secured: true)]
        let list = ControlsLogic.networks(found, connectedTo: "Harbour Guest")
        #expect(list.map(\.name) == ["Harbour Guest", "Cafe", "Library"])
        #expect(list[0].connected && !list[1].connected)
        #expect(list[1].signal == -50, "its strongest")
        #expect(ControlsLogic.networks(found, connectedTo: nil).first?.name == "Cafe")
        #expect(ControlsLogic.bars(-40) == 3 && ControlsLogic.bars(-70) == 2 && ControlsLogic.bars(-88) == 1)
    }

    @Test func devicesAreListedConnectedOnesFirst() {
        let list = ControlsLogic.devices([BluetoothDevice(id: "1", name: "keyboard", connected: false), BluetoothDevice(id: "2", name: "Headphones", connected: true),
                                          BluetoothDevice(id: "3", name: "", connected: true), BluetoothDevice(id: "4", name: "Earbuds", connected: false)])
        #expect(list.map(\.name) == ["Headphones", "Earbuds", "keyboard"])
    }

    @Test func thePopupsSayItInOneWord() {
        let v = ControlsLogic.volumePopup(0.4375, muted: false)
        #expect(v.kind == .level(0.4375) && v.body == "44%" && v.key == "volume")
        #expect(ControlsLogic.volumePopup(0.4375, muted: true).kind == .level(0))
        #expect(ControlsLogic.volumePopup(0.4375, muted: true).body == "Muted")
        #expect(ControlsLogic.micPopup(muted: true).title == "Muted" && ControlsLogic.micPopup(muted: false).title == "On")
        #expect(ControlsLogic.capsPopup(on: true).title == "On" && ControlsLogic.capsPopup(on: true).body == "Caps Lock")
        let bt = ControlsLogic.bluetoothPopup("Headphones", connected: true, battery: 80)
        #expect(bt.title == "Headphones" && bt.body == "Connected · 80%" && bt.kind == .message)
        #expect(ControlsLogic.bluetoothPopup("Headphones", connected: false, battery: nil).body == "Disconnected")
        let unnamed = ControlsLogic.bluetoothPopup(nil, connected: true, battery: nil)
        #expect(unnamed.title == "Bluetooth" && unnamed.body == "Connected" && unnamed.kind == .message)
        #expect(ControlsLogic.wifiPopup("Harbour Guest", connected: true).title == "Harbour Guest")
        #expect(ControlsLogic.wifiPopup(nil, connected: false).title == "Wi-Fi")
        #expect(ControlsLogic.powerPopup(Battery(percent: 64, charging: true, pluggedIn: true)).title == "64%")
    }

    @Test func aNetworkJoinedOrLeftIsNewsWithOrWithoutItsName() {
        #expect(ControlsLogic.wifiChange((false, nil), (true, "Cafe")) == true)
        #expect(ControlsLogic.wifiChange((false, nil), (true, nil)) == true)
        #expect(ControlsLogic.wifiChange((true, nil), (false, nil)) == false)
        #expect(ControlsLogic.wifiChange((true, "Cafe"), (true, "Library")) == true, "from one network to another")
        #expect(ControlsLogic.wifiChange((true, "Cafe"), (true, "Cafe")) == nil)
        #expect(ControlsLogic.wifiChange((false, nil), (false, nil)) == nil)
        // The Location permission was given, or taken back: the same network.
        #expect(ControlsLogic.wifiChange((true, nil), (true, "Cafe")) == nil)
        #expect(ControlsLogic.wifiChange((true, "Cafe"), (true, nil)) == nil)
    }

    @Test func onlyTheChargerGoingInOrOutAndDevicesComingOrGoingAreNews() {
        let a = Battery(percent: 64, charging: false, pluggedIn: false)
        #expect(ControlsLogic.powerChanged(a, Battery(percent: 64, charging: true, pluggedIn: true)))
        #expect(!ControlsLogic.powerChanged(a, Battery(percent: 63, charging: false, pluggedIn: false)), "a percent less is no news")
        #expect(!ControlsLogic.powerChanged(nil, a), "the first reading is no news")
        let before = [BluetoothDevice(id: "1", name: "Headphones", connected: true), BluetoothDevice(id: "2", name: "Keyboard", connected: false)]
        let now = [BluetoothDevice(id: "1", name: "Headphones", connected: false), BluetoothDevice(id: "2", name: "Keyboard", connected: true)]
        let changes = ControlsLogic.bluetoothChanges(before, now)
        #expect(changes.map { $0.device.name } == ["Keyboard", "Headphones"])
        #expect(changes.map { $0.connected } == [true, false])
        #expect(ControlsLogic.bluetoothChanges(before, before).isEmpty)
    }
}
