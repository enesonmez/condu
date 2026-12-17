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
        #expect(TaskLogic.matchScore("Web Browser", "  ") == nil)
        let rows = [row("Notes", cpu: 0, mem: 10), row("Web Browser", cpu: 0, mem: 900), row("Browser Tools", cpu: 0, mem: 20)]
        #expect(TaskLogic.find(rows, "bro").map(\.name) == ["Browser Tools", "Web Browser"])
        #expect(TaskLogic.find(rows, "o").map(\.name) == ["Web Browser", "Browser Tools", "Notes"], "equal matches: the bigger first")
        #expect(TaskLogic.find(rows, "zzz").isEmpty)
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
        #expect(h.last == 200)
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
        #expect(s.items.isEmpty && s.closed == [3])
    }

    @Test func condusOwnNoticesStayWhenTheCentreIsReadAgain() {
        var s = NoticeStore()
        s.upsert(Notice(id: -1, appID: "dev.condu.mac", app: "Condu", title: "Tea", body: "", at: 50))
        _ = s.sync([n(7, "Mail", 10)])
        _ = s.sync([])
        #expect(s.items.map(\.id) == [-1])
    }

    @Test func onlyWhatIsNewAfterTheFirstLookPopsUpAndNotFromMutedApps() {
        let fresh = [n(1, "Mail", 10), n(2, "Chat", 30)]
        #expect(Notices.popups(fresh, muted: [], primed: false).isEmpty, "what was there at the start isn't news")
        #expect(Notices.popups(fresh, muted: ["chat"], primed: true).map(\.id) == [1])
        #expect(Notices.muted(["Mail"], with: "mail") == ["Mail"])
        #expect(Notices.muted(["Mail"], with: "Chat") == ["Mail", "Chat"])
        #expect(Notices.unread(2, fresh: 3, open: false) == 5)
        #expect(Notices.unread(2, fresh: 3, open: true) == 0)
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
        #expect(Notices.read(id: 8, appID: "a.b", data: ["req": [:]], delivered: 0, appName: name) == nil)
        #expect(Notices.read(id: 9, appID: "a.b", data: [:], delivered: 0, appName: name) == nil)
        let long = Notices.read(id: 10, appID: "a.b", data: ["req": ["titl": String(repeating: "t", count: 900), "body": String(repeating: "b", count: 5000)]],
                                delivered: 0, appName: name)
        #expect(long?.title.count == 200 && long?.body.count == 600)
        #expect(Notices.fallbackName("com.example.photos") == "Photos")
    }
}
