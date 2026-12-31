import AppKit
import CoreAudio
import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

private let light = Theme.builtins().first { $0.name == "light" }!.theme

private func inTurkish(_ body: () -> Void) {
    I18n.shared.use(.tr, folder: AppResources.url("lang"))
    body()
    I18n.shared.use(.en, folder: AppResources.url("lang"))
}

/// A made-up app icon: a rounded square in a colour of its own, with the app's first letter.
func madeUpIcon(_ path: String) -> NSImage? {
    let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
    guard !name.isEmpty else { return nil }
    let hue = Double(name.utf8.reduce(0) { $0 + Int($1) } * 47 % 360)
    let c = Theme.rgb(h: hue, s: 0.55, v: 0.85)
    let (image, _) = Painter.picture(width: 40, height: 40, theme: Theme()) { p in
        p.fill(Rect(x: 2, y: 2, w: 36, h: 36), c, radius: 9)
        p.text(String(name.prefix(1)).uppercased(), in: Rect(x: 2, y: 2, w: 36, h: 36), size: 20, weight: .bold, color: .white, align: .centre)
    }
    return image.map { NSImage(cgImage: $0, size: NSSize(width: 40, height: 40)) }
}

extension FakeHost {
    /// Apps exist where the test says and have made-up icons.
    @discardableResult
    func fakeApps() -> FakeSources {
        let s = FakeSources()
        s.icons = madeUpIcon
        services.slots["search"] = s as SearchSources
        return s
    }

    @discardableResult
    func fakeUsage() -> ScriptedUsage {
        let u = ScriptedUsage()
        services.slots["usage"] = u as UsageSource
        return u
    }

    @discardableResult
    func fakeProcesses() -> ScriptedProcesses {
        let p = ScriptedProcesses()
        services.slots["processes"] = p as ProcessSource
        return p
    }
}

/// The clock of the tests is the real one moved on, so a few milliseconds pass between two looks.
private func near(_ value: Any?, _ wanted: Int) -> Bool {
    guard let v = value as? Int else { return false }
    return abs(v - wanted) < 200
}

private func app(_ name: String) -> FrontApp {
    FrontApp(name: name, path: "/Applications/\(name).app")
}

@Suite struct ScreenTimeTab {
    /// A week as somebody might have spent it.
    static func week(_ today: Int) -> ScreenLog {
        var log = ScreenLog()
        let apps: [(String, Int)] = [("Browser", 124), ("Code editor", 96), ("Chat", 41), ("Space Racer: Anniversary Edition Remastered", 35), ("Music", 18),
                                     ("Photos", 7), ("Notes", 0)]
        for (back, part) in [(6, 60), (5, 85), (4, 40), (3, 110), (2, 75), (1, 125), (0, 100)] {
            for (name, minutes) in apps { log.add(day: today - back, app(name), ms: minutes * 600 * part) }
        }
        for (name, minutes) in [("Chat", 185), ("Music", 142), ("Browser", 75), ("Code editor", 34)] { log.addBehind(day: today, name, ms: minutes * 60_000) }
        return log
    }

    @Test func drawsTodayADayAndTheWeek() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeApps()
        host.fakeUsage()
        let panel = ScreenTimePanel(host: host)
        let today = TestClock.monday.number
        panel.opened()
        Draw.panel(panel, "screentime/empty")
        Draw.panel(panel, "screentime/empty-narrow", w: Draw.narrow.w)
        panel.pretend(ScreenTimeTab.week(today))
        panel.opened()
        var p = Draw.panel(panel, "screentime/today")
        Draw.panel(panel, "screentime/today-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "screentime/today-light", theme: light)
        #expect(panel.debugState()["apps"] as? Int == 7)
        // Today beside yesterday; with nothing counted yesterday, the date.
        func drawn() -> [String] { TextWork.count { Draw.panel(panel, "screentime/scratch") }.drawn }
        #expect(drawn().contains("1 h 20 min less than yesterday"), "\(drawn().prefix(4))")
        var first = ScreenLog()
        first.add(day: today, app("Browser"), ms: 3_600_000)
        panel.pretend(first)
        #expect(drawn().contains("Monday, 7 December") && !drawn().contains { $0.contains("yesterday") })
        first.add(day: today - 1, app("Browser"), ms: 1_800_000)
        panel.pretend(first)
        #expect(drawn().contains("30 min more than yesterday"))
        panel.pretend(ScreenTimeTab.week(today))
        #expect(Draw.click(panel, p, "time.week"))
        #expect(panel.debugState()["shown"] as? String == "week")
        p = Draw.panel(panel, "screentime/week")
        Draw.panel(panel, "screentime/week-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "time.day:\(today - 3)"))
        #expect(panel.debugState()["shown"] as? String == "day 3")
        // Another day is neither of the two buttons.
        func lit() -> Data? { Painter.picture(width: Draw.usual.w, height: 34, theme: host.theme) { q in panel.draw(q, Rect(x: 0, y: 0, w: Draw.usual.w, h: Draw.usual.h)) }.image?.dataProvider?.data as Data? }
        let friday = lit()
        panel.act(Action("time.today"))
        #expect(lit() != friday)
        panel.act(Action("time.day", String(today - 3)))
        Draw.panel(panel, "screentime/a-day-narrow", w: Draw.narrow.w)
        // The weekday once: the date beside it has none of its own.
        let words = TextWork.count { Draw.panel(panel, "screentime/a-day") }.drawn
        #expect(words.contains("Friday, 4 December"), "\(words.prefix(5))")
        panel.act(Action("time.day", String(today - 1)))
        Draw.panel(panel, "screentime/yesterday")
        #expect(Draw.click(panel, p, "time.day:\(today)"))
        #expect(panel.debugState()["shown"] as? String == "today")
        panel.scrolled(dy: -300, x: 0, y: 0)
        Draw.panel(panel, "screentime/scrolled")
        inTurkish {
            Draw.panel(panel, "tr/screentime")
            Draw.panel(panel, "tr/screentime-narrow", w: Draw.narrow.w)
        }
    }

    @Test func theAppInFrontIsCountedWhileTheIslandIsClosedAndKeptAsNamesAndMinutes() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let usage = host.fakeUsage()
        usage.app = app("Code editor")
        usage.apps = ["Code editor", "Browser", "Chat"]
        let panel = ScreenTimePanel(host: host)
        panel.start()
        #expect(usage.watched)
        #expect(panel.debugState()["counting"] as? Bool == true)
        for _ in 0..<8 { TestClock.advance(minutes: 0.25) }
        // Another app comes to the front: macOS says so, and the time until then was the editor's.
        usage.app = app("Browser")
        usage.say(.front)
        for _ in 0..<4 { TestClock.advance(minutes: 0.25) }
        #expect(near(panel.debugState()["totalMs"], 180_000))
        // Nobody there for a while: nothing is counted.
        usage.idleMs = 5 * 60_000
        for _ in 0..<4 { TestClock.advance(minutes: 0.25) }
        #expect(near(panel.debugState()["totalMs"], 180_000))
        usage.idleMs = 0
        // The screen goes off: counting stops, and what was counted is written.
        usage.say(.away)
        #expect(panel.debugState()["counting"] as? Bool == false)
        let file = try String(contentsOf: host.gate.dataDir.appendingPathComponent("screentime.json"), encoding: .utf8)
        #expect(file.contains("Code editor") && file.contains("Browser"))
        TestClock.advance(minutes: 30)
        usage.say(.back)
        TestClock.advance(minutes: 0.25)
        #expect(near(panel.debugState()["totalMs"], 195_000), "the half hour with the screen off is nobody's")
        panel.stop()
        #expect(!usage.watched)
        let kept: ScreenLog = host.kept("screentime.json", ScreenLog())
        let today = TestClock.monday.number
        #expect(kept.apps(today...today).map(\.name) == ["Code editor", "Browser"])
        #expect(near(kept.apps(today...today).first?.front, 120_000))
        // It reads back after a restart.
        let again = ScreenTimePanel(host: host)
        again.start()
        #expect(near(again.debugState()["totalMs"], 195_000))
        again.stop()
    }

    @Test func theBinForgetsEverythingOnlyOnTheSecondClick() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.fakeApps()
        host.fakeUsage()
        let panel = ScreenTimePanel(host: host)
        panel.pretend(ScreenTimeTab.week(TestClock.monday.number))
        panel.opened()
        var p = Draw.panel(panel, "screentime/before-clear")
        #expect(Draw.click(panel, p, "time.clear"))
        #expect(panel.debugState()["clearAsked"] as? Bool == true)
        #expect(panel.debugState()["apps"] as? Int == 7, "nothing is forgotten yet")
        p = Draw.panel(panel, "screentime/clear-asked")
        Draw.panel(panel, "screentime/clear-asked-narrow", w: Draw.narrow.w)
        // In Turkish the question is wide: nothing else stands in its line.
        inTurkish {
            for (name, w) in [("", Draw.usual.w), ("-narrow", Draw.narrow.w)] {
                let asked = Draw.panel(panel, "tr/screentime-clear\(name)", w: w)
                #expect(asked?.hits.region(for: Action("time.clear")) != nil && asked?.hits.region(for: Action("time.week")) == nil)
            }
        }
        // Not clicked again in time: it is as before.
        TestClock.advance(minutes: 0.1)
        #expect(panel.debugState()["clearAsked"] as? Bool == false)
        p = Draw.panel(panel, "screentime/clear-lapsed")
        #expect(Draw.click(panel, p, "time.clear"))
        p = Draw.panel(panel, "screentime/clear-asked-again")
        #expect(Draw.click(panel, p, "time.clear"))
        #expect(panel.debugState()["weekMs"] as? Int == 0)
        #expect(host.kept("screentime.json", ScreenTimeTab.week(1)).isEmpty)
        Draw.panel(panel, "screentime/cleared")
    }

    @Test func theRealMacSaysWhatIsInFrontWithoutBeingAskedInALoop() {
        // Only that the calls answer: what they answer is this Mac's own and is not looked at.
        let usage = MacUsage()
        #expect(usage.idleMs >= 0)
        _ = usage.playing
        _ = usage.front()
        #expect(usage.running().count >= 0)
        usage.watch { _ in }
        usage.unwatch()
    }
}

@Suite struct TaskManagerTab {
    static let browser = "/Applications/Browser.app", editor = "/Applications/Code editor.app", chat = "/Applications/Chat.app"
    static let long = "/Applications/Space Racer Anniversary Edition Remastered.app"

    static func sample(_ n: UInt64) -> SystemSample {
        var s = SystemSample()
        s.atNs = n * 1_000_000_000
        s.cpus = 8
        // A graph with some life in it; at every thirteenth look it is 37%.
        s.cpuBusy = 1000 + (1...n).reduce(0) { $0 + [37, 31, 24, 29, 41, 45, 38, 33, 52, 58, 49, 40, 35][Int($1 % 13)] }
        s.cpuAll = 10_000 + n * 100
        s.memoryAll = 16 * 1024 * 1024 * 1024
        s.memoryUsed = (9 + n % 2) * 1024 * 1024 * 1024
        s.diskBytes = n * 3_400_000
        s.netBytes = n * 820_000
        let mb: UInt64 = 1024 * 1024
        func p(_ pid: Int, _ path: String, _ cpuMsPerSecond: UInt64, _ mem: UInt64) -> ProcSample {
            ProcSample(pid: pid, started: 1, path: path, cpuNs: n * cpuMsPerSecond * 1_000_000, memory: mem * mb)
        }
        s.procs = [
            p(10, "\(browser)/Contents/MacOS/Browser", 900, 1400), p(11, "\(browser)/Contents/Frameworks/Helper.app/Contents/MacOS/Helper", 2400, 2300),
            p(20, "\(editor)/Contents/MacOS/Editor", 5200, 980), p(30, "\(chat)/Contents/MacOS/Chat", 40, 410),
            p(40, "\(long)/Contents/MacOS/Racer", 310, 760), p(50, "/usr/libexec/indexer", 1200, 95), p(51, "/usr/sbin/somed", 4, 12),
            p(60, "/Applications/Notes.app/Contents/MacOS/Notes", 0, 88), p(70, "/Applications/Music.app/Contents/MacOS/Music", 160, 240),
            p(80, "/Applications/Photos.app/Contents/MacOS/Photos", 0, 350),
        ]
        s.names = [long: "Space Racer: Anniversary Edition Remastered"]
        return s
    }

    func made(_ host: FakeHost) -> (TaskPanel, ScriptedProcesses) {
        host.fakeApps()
        let source = host.fakeProcesses()
        source.samples = (1...70).map { TaskManagerTab.sample(UInt64($0)) }
        source.endable = [TaskManagerTab.browser, TaskManagerTab.editor, TaskManagerTab.chat, TaskManagerTab.long]
        return (TaskPanel(host: host), source)
    }

    @Test func drawsTheGraphsAndTheListByMemoryOrProcessor() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[taskmgr]\nsort = \"memory\"\n")
        let (panel, _) = made(host)
        panel.opened()
        #expect(panel.debugState()["measured"] as? Bool == false, "one look is not a measurement yet")
        Draw.panel(panel, "taskmgr/measuring")
        // (For the README a full graph.)
        for _ in 0..<(Draw.shooting ? 64 : 12) { panel.measure() }
        var state = panel.debugState()
        #expect(state["measured"] as? Bool == true)
        #expect(state["rows"] as? Int == 9, "a browser and its helper are one row")
        #expect(state["first"] as? String == "Browser")
        #expect(state["endable"] as? Int == 4)
        var p = Draw.panel(panel, "taskmgr/by-memory")
        Draw.panel(panel, "taskmgr/by-memory-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "taskmgr/by-memory-light", theme: light)
        #expect(Draw.click(panel, p, "task.sort:cpu"))
        #expect(host.sets == ["taskmgr.sort=\"cpu\""])
        state = panel.debugState()
        #expect(state["first"] as? String == "Code editor")
        #expect(state["cpu"] as? Int == 37)
        p = Draw.panel(panel, "taskmgr/by-cpu")
        // Only apps of the user's own have the button that ends them.
        let ends = p?.hits.regions.filter { $0.action.id == "task.end" }.map(\.action.arg) ?? []
        #expect(Set(ends).isSubset(of: [TaskManagerTab.browser, TaskManagerTab.editor, TaskManagerTab.chat, TaskManagerTab.long]))
        #expect(!ends.isEmpty)
        panel.scrolled(dy: -200, x: 0, y: 0)
        Draw.panel(panel, "taskmgr/scrolled")
        inTurkish {
            Draw.panel(panel, "tr/taskmgr")
            Draw.panel(panel, "tr/taskmgr-narrow", w: Draw.narrow.w)
        }
        // Typing finds an app; nothing found is said.
        panel.fieldChanged("task.find", "ra")
        #expect(panel.debugState()["first"] as? String == "Space Racer: Anniversary Edition Remastered")
        Draw.panel(panel, "taskmgr/found")
        Draw.panel(panel, "taskmgr/found-narrow", w: Draw.narrow.w)
        panel.fieldChanged("task.find", "zzzz")
        #expect(panel.debugState()["shown"] as? Int == 0)
        Draw.panel(panel, "taskmgr/none-found")
        // Closed, nothing of the Mac is held and nothing is measured.
        panel.closed()
        state = panel.debugState()
        #expect(state["rows"] as? Int == 0 && state["measuring"] as? Bool == false && state["measured"] as? Bool == false)
    }

    @Test func anAppIsAskedToQuitAndForcedOnlyAfterASecondYes() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        source.stubborn = [TaskManagerTab.chat]
        panel.opened()
        for _ in 0..<3 { panel.measure() }
        var p = Draw.panel(panel, "taskmgr/before-end")
        #expect(Draw.click(panel, p, "task.end:\(TaskManagerTab.chat)"))
        #expect(panel.debugState()["end"] as? String == "confirm")
        #expect(source.quits.isEmpty, "nothing is done before End is pressed")
        #expect(panel.holdsOpen)
        p = Draw.panel(panel, "taskmgr/confirm")
        Draw.panel(panel, "taskmgr/confirm-narrow", w: Draw.narrow.w)
        // Cancel leaves the app alone.
        #expect(Draw.click(panel, p, "task.cancel"))
        #expect(panel.debugState()["end"] as? String == "idle")
        panel.act(Action("task.end", TaskManagerTab.chat))
        p = Draw.panel(panel, "taskmgr/confirm-again")
        #expect(Draw.click(panel, p, "task.confirm"))
        #expect(source.quits == [TaskManagerTab.chat])
        #expect(source.forced.isEmpty)
        #expect(panel.debugState()["end"] as? String == "closing")
        Draw.panel(panel, "taskmgr/closing")
        // It doesn't quit: after three seconds forcing is offered, not done.
        TestClock.advance(minutes: 0.06)
        panel.measure()
        #expect(panel.debugState()["end"] as? String == "offerForce")
        #expect(source.forced.isEmpty)
        p = Draw.panel(panel, "taskmgr/force-offered")
        Draw.panel(panel, "taskmgr/force-offered-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/taskmgr-force-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, p, "task.force"))
        #expect(source.forced == [TaskManagerTab.chat])
        panel.measure()
        #expect(panel.debugState()["end"] as? String == "done")
        panel.measure()
        #expect(panel.debugState()["end"] as? String == "idle")
        #expect(!panel.holdsOpen)
        // One that quits when asked needs no second question.
        panel.act(Action("task.end", TaskManagerTab.editor))
        panel.act(Action("task.confirm"))
        panel.measure()
        #expect(panel.debugState()["end"] as? String == "done")
        #expect(source.forced == [TaskManagerTab.chat])
    }

    @Test func whatIsNotAnAppOfTheUsersOwnIsNeverEndedFromHere() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        panel.opened()
        for _ in 0..<3 { panel.measure() }
        for key in ["/usr/libexec/indexer", "/Applications/Notes.app", "/System/Library/CoreServices/Finder.app", ""] {
            panel.act(Action("task.end", key))
            #expect(panel.debugState()["end"] as? String == "idle", "\(key)")
        }
        panel.act(Action("task.confirm"))
        panel.act(Action("task.force"))
        #expect(source.quits.isEmpty && source.forced.isEmpty)
        // An app that is gone by the time End is pressed is not asked.
        panel.act(Action("task.end", TaskManagerTab.browser))
        source.endable.remove(TaskManagerTab.browser)
        panel.act(Action("task.confirm"))
        #expect(source.quits.isEmpty)
        #expect(panel.debugState()["end"] as? String == "idle")
    }

    @Test func aReadingThatComesBackAfterTheTabClosedIsDropped() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, _) = made(host)
        var late: [() -> Void] = []
        let work = Work.inline
        work.main = { late.append($0) }
        host.services.slots["work"] = work
        panel.opened()
        panel.closed()
        late.forEach { $0() }
        late = []
        // Reopened: the first reading is only a first one, not an average over the time in between.
        panel.opened()
        late.forEach { $0() }
        #expect(panel.debugState()["measured"] as? Bool == false)
        late = []
        panel.measure()
        late.forEach { $0() }
        #expect(panel.debugState()["measured"] as? Bool == true)
    }

    @Test func theAppsThatCanBeEndedAreAskedOncePerReadingNotOncePerRow() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        panel.opened()
        for _ in 0..<3 { panel.measure() }
        #expect(source.endAsked == 0, "the sample brings the set; no row is asked on its own")
        #expect(panel.debugState()["endable"] as? Int == 4)
    }

    @Test func theFirstLookWaitsUntilTheIslandStandsAtItsSize() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        host.moving = true
        panel.opened()
        #expect(source.looks == 0 && panel.debugState()["measuring"] as? Bool == true, "nothing is measured while the island opens")
        // (As its timer does, a tenth of a second on.)
        panel.begin()
        #expect(source.looks == 0)
        host.moving = false
        panel.begin()
        #expect(source.looks == 1 && panel.debugState()["measured"] as? Bool == false, "the first look; numbers come with the second")
        panel.measure()
        #expect(panel.debugState()["measured"] as? Bool == true)
        // Closed while it still waits: it waits no longer.
        panel.closed()
        host.moving = true
        panel.opened()
        panel.closed()
        #expect(panel.debugState()["measuring"] as? Bool == false && source.looks == 2)
    }

    @Test func aLookIsHandedTheOneBeforeUntilTheTabCloses() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        panel.opened()
        #expect(source.followed == 0, "the first look has nothing to take the apps' names from")
        for _ in 0..<3 { panel.measure() }
        #expect(source.followed == 3)
        panel.closed()
        panel.opened()
        #expect(source.followed == 3, "nothing of the Mac was held while the tab was closed")
    }

    @Test func theRealMacCanBeMeasured() {
        // Counts only: which programs run on this Mac is not looked at.
        let source = MacProcesses()
        let first = source.sample(after: nil)
        Thread.sleep(forTimeInterval: 0.25)
        let second = source.sample(after: first)
        #expect(first.namesAtNs == first.atNs && !first.names.isEmpty && !first.apps.isEmpty)
        // macOS is not asked about the same apps again a moment later, and is after a while.
        if second.apps == first.apps { #expect(second.namesAtNs == first.namesAtNs && second.names == first.names && second.endable == first.endable) }
        var old = first
        old.namesAtNs = first.atNs - TaskLogic.namesEveryNs
        let third = source.sample(after: old)
        #expect(third.namesAtNs == third.atNs)
        #expect(second.atNs > first.atNs)
        #expect(second.cpuAll > first.cpuAll)
        #expect(second.cpuBusy >= first.cpuBusy && second.cpuBusy <= second.cpuAll)
        #expect(first.memoryAll > 1024 * 1024 * 1024)
        #expect(first.memoryUsed > 0 && first.memoryUsed <= first.memoryAll)
        #expect(first.procs.count > 10)
        #expect(first.procs.allSatisfy { !$0.path.isEmpty })
        let me = Int(ProcessInfo.processInfo.processIdentifier)
        #expect(first.procs.contains { $0.pid == me && $0.memory > 1024 * 1024 }, "this test itself is among them")
        let before = Dictionary(first.procs.map { ($0.id, $0.cpuNs) }, uniquingKeysWith: { a, _ in a })
        let rows = TaskLogic.group(before: before, now: second.procs, elapsedNs: second.atNs - first.atNs, cpus: second.cpus)
        #expect(rows.allSatisfy { $0.cpu >= 0 && $0.cpu <= 100 })
        #expect(rows.contains { $0.isApp })
        // Nothing that isn't there is ended, and the things macOS itself runs can't be.
        #expect(!source.canEnd("/Applications/No Such App At All.app"))
        #expect(source.quit("/Applications/No Such App At All.app") == 0)
        #expect(!source.canEnd("/System/Library/CoreServices/Finder.app"))
        #expect(!first.endable.contains("/System/Library/CoreServices/Finder.app"))
        #expect(!source.alive("/Applications/No Such App At All.app"))
    }
}

import SQLite3

extension FakeHost {
    @discardableResult
    func fakeNotices() -> ScriptedNotices {
        let n = ScriptedNotices()
        services.slots["notices"] = n as NoticeSource
        return n
    }
}

@Suite struct NotificationsTab {
    static func some(_ now: Double) -> [Notice] {
        [
            Notice(id: 11, appID: "com.example.chat", app: "Chat", title: "Sam", body: "Lunch at one? I found a new place by the river that does a very good soup.", at: now - 120),
            Notice(id: 12, appID: "com.example.chat", app: "Chat", title: "Design team", body: "Mira: the new icons are in the shared folder", at: now - 900),
            Notice(id: 13, appID: "com.example.mail", app: "Mail", title: "Your order has shipped and will arrive on Thursday between nine and eleven",
                   body: "Track it with the link in this message.", at: now - 3600),
            Notice(id: 14, appID: "com.example.calendar", app: "Calendar", title: "Stand-up", body: "in 10 minutes", at: now - 30),
        ]
    }

    func made(_ host: FakeHost) -> (NotificationsPanel, ScriptedNotices) {
        host.fakeApps()
        let source = host.fakeNotices()
        let panel = NotificationsPanel(host: host)
        panel.start()
        return (panel, source)
    }

    @Test func theCentreIsNotReadUntilTheUserSwitchesItOn() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        host.onConfig = { [weak panel] in panel?.configChanged() }
        #expect(source.reads == 0 && !source.watched, "off by default: the first read is what makes macOS ask")
        panel.opened()
        #expect(source.reads == 0)
        let p = Draw.panel(panel, "notifications/off")
        Draw.panel(panel, "notifications/off-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "notifications/off-light", theme: light)
        inTurkish { Draw.panel(panel, "tr/notifications-off-narrow", w: Draw.narrow.w) }
        // What Condu itself says shows here all the same.
        host.show(Popup(kind: .message, symbols: ["bell"], title: "Tea", body: "14:15", canWait: true))
        NotificationCenter.default.post(name: IslandController.said, object: nil, userInfo: ["title": "Tea", "body": "14:15"])
        #expect(panel.debugState()["own"] as? Int == 1)
        Draw.panel(panel, "notifications/only-own")
        // Switched on, macOS says no: the tab says how to allow it, and opens that page of System Settings.
        source.answer = .failure(.needsAccess)
        #expect(Draw.click(panel, p, "notice.enable"))
        #expect(host.sets == ["notifications.system=true"])
        #expect(source.reads == 1 && source.watched)
        #expect(panel.debugState()["problem"] as? String == "needsAccess")
        Draw.panel(panel, "notifications/needs-access-with-own")
        panel.act(Action("notice.close", "-1"))
        let q = Draw.panel(panel, "notifications/needs-access")
        Draw.panel(panel, "notifications/needs-access-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/notifications-access-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, q, "notice.settings"))
        #expect(host.opened.map(\.absoluteString) == ["x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"])
        // A layout it doesn't know is said, not guessed at.
        source.answer = .failure(.unreadable)
        source.say()
        TestClock.advance(minutes: 0.05)
        panel.opened()
        #expect(panel.debugState()["problem"] as? String == "unreadable")
        Draw.panel(panel, "notifications/unreadable")
        Draw.panel(panel, "notifications/unreadable-narrow", w: Draw.narrow.w)
        panel.stop()
        #expect(!source.watched)
    }

    @Test func oneReadOrDismissedElsewhereIsNoLongerCountedOnTheClosedIsland() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        host.isOpen = false
        let all = NotificationsTab.some(Now.date.timeIntervalSince1970)
        let (panel, source) = made(host)
        source.answer = .success(all)
        source.say()
        panel.settle.flush()
        #expect(panel.badge == 4)
        let told = host.liveChanges
        // Two of them read in their app: the centre no longer holds them.
        source.answer = .success(all.filter { $0.id != 12 && $0.id != 13 })
        source.say()
        panel.settle.flush()
        #expect(panel.badge == 2)
        #expect(host.liveChanges > told, "the closed island is told")
        panel.opened()
        #expect(panel.badge == 0)
        Draw.panel(panel, "notifications/read-elsewhere")
        panel.closed()
        panel.stop()
    }

    @Test func aClosedNotificationStaysClosedAfterARestartAndOnlyItsNumberAndTimeAreKept() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        let all = NotificationsTab.some(Now.date.timeIntervalSince1970)
        var (panel, source) = made(host)
        source.answer = .success(all)
        source.say()
        panel.settle.flush()
        panel.opened()
        NotificationCenter.default.post(name: IslandController.said, object: nil, userInfo: ["title": "Tea", "body": "14:15"])
        let p = Draw.panel(panel, "notifications/before-restart")
        #expect(Draw.click(panel, p, "notice.close:14"))
        panel.act(Action("notice.close", "-1"))
        let kept = host.kept("notices-closed.json", [Int: Double]())
        #expect(kept == [14: all[3].at], "Condu's own are not kept: they are numbered anew at every start")
        let text = try String(contentsOf: host.gate.dataDir.appendingPathComponent("notices-closed.json"), encoding: .utf8)
        #expect(!text.contains("Stand-up") && !text.contains("Calendar") && !text.contains("Tea"), "nothing of what it said")
        panel.closed()
        panel.stop()
        // Condu starts again; the centre still holds them all.
        source = host.fakeNotices()
        source.answer = .success(all)
        panel = NotificationsPanel(host: host)
        panel.start()
        panel.opened()
        #expect(panel.debugState()["count"] as? Int == 3)
        Draw.panel(panel, "notifications/after-restart")
        // Dismissed in the centre: forgotten in the file too.
        source.answer = .success(Array(all.prefix(3)))
        source.say()
        panel.settle.flush()
        #expect(host.kept("notices-closed.json", [14: 0.0]).isEmpty)
        panel.closed()
        panel.stop()
    }

    @Test func anAppThatIsGoneIsLookedForOnceNotAtEveryDraw() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        let apps = host.fakeApps()
        apps.gone = ["/Applications/Chat.app"]
        let source = host.fakeNotices()
        source.answer = .success(NotificationsTab.some(Now.date.timeIntervalSince1970))
        let panel = NotificationsPanel(host: host)
        panel.start()
        panel.opened()
        for _ in 0..<3 { Draw.panel(panel, "notifications/gone-app") }
        #expect(source.pathsAsked > 0 && source.pathsAsked <= 3, "each app of the list asked about once, found or not")
    }

    @Test func whatWasThereBeforeIsNoNewsOnceTheCentreCanBeReadAgain() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        host.fakeApps()
        host.isOpen = false
        let source = host.fakeNotices()
        let old = NotificationsTab.some(Now.date.timeIntervalSince1970)
        source.answer = .success(old)
        let panel = NotificationsPanel(host: host)
        panel.start()
        for answer in [.failure(.unreadable), .success(old)] as [Result<[Notice], NoticeProblem>] {
            source.answer = answer
            source.say()
            panel.settle.flush()
        }
        #expect(panel.badge == 0 && host.popups.isEmpty)
        panel.stop()
    }

    @Test func aChangeOfAnotherSettingDoesNotReadTheCentreAgain() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        host.fakeApps()
        let source = host.fakeNotices()
        let panel = NotificationsPanel(host: host)
        panel.start()
        #expect(source.reads == 1)
        panel.configChanged()
        panel.configChanged()
        #expect(source.reads == 1, "the theme, a mute or a popup is no reason to read the file")
        host.setConfig(table: "notifications", key: "system", value: "false")
        panel.configChanged()
        #expect(!source.watched)
        host.setConfig(table: "notifications", key: "system", value: "true")
        panel.configChanged()
        #expect(source.reads == 2 && source.watched, "switched on: read, and listened to")
        panel.stop()
    }

    @Test func whatWasThereAtTheStartIsNotNewsAndTheFileIsNotReadAtEveryWrite() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        host.isOpen = false
        let now = Now.date.timeIntervalSince1970
        host.fakeApps()
        let source = host.fakeNotices()
        source.answer = .success(Array(NotificationsTab.some(now).prefix(3)))
        let panel = NotificationsPanel(host: host)
        panel.start()
        #expect(source.reads == 1 && source.watched)
        #expect(panel.debugState()["count"] as? Int == 3)
        #expect(panel.debugState()["groups"] as? Int == 2)
        #expect(host.popups.isEmpty, "what was there at the start isn't news")
        #expect(panel.badge == 0)
        // The centre's file changes several times in a row: it is read once, a moment later.
        source.answer = .success(NotificationsTab.some(now))
        source.say()
        source.say()
        source.say()
        #expect(source.reads == 1, "not at every write: once it has settled")
        // Opening the tab reads at once; seen there, the new one is no news for the badge.
        panel.opened()
        #expect(source.reads == 2)
        #expect(panel.debugState()["count"] as? Int == 4)
        #expect(panel.badge == 0)
        panel.closed()
        panel.stop()
    }

    @Test func aNewNotificationPopsUpWithTheIslandClosedUnlessItsAppIsMuted() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\nmute = [\"Mail\"]\n")
        host.isOpen = false
        let now = Now.date.timeIntervalSince1970
        host.fakeApps()
        let source = host.fakeNotices()
        source.answer = .success(Array(NotificationsTab.some(now).prefix(2)))
        // Slow work is done on the spot in tests, so the first read is in at once.
        let panel = NotificationsPanel(host: host)
        panel.start()
        #expect(panel.debugState()["primed"] as? Bool == true)
        source.answer = .success(NotificationsTab.some(now))
        source.say()
        panel.settle.flush()
        #expect(host.popups.map(\.title) == ["Calendar: Stand-up"], "one popup for what came in; nothing from the muted app")
        #expect(host.popups.first?.action == Action("tab", "notifications"))
        #expect(panel.badge == 1, "the muted one is listed but not counted as news")
        #expect(host.liveChanges >= 1)
        source.say()
        panel.settle.flush()
        #expect(host.popups.count == 1, "said once")
        // Opening the tab takes the count away.
        panel.opened()
        #expect(panel.badge == 0)
        var p = Draw.panel(panel, "notifications/some")
        Draw.panel(panel, "notifications/some-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "notifications/some-light", theme: light)
        inTurkish {
            Draw.panel(panel, "tr/notifications")
            Draw.panel(panel, "tr/notifications-narrow", w: Draw.narrow.w)
        }
        // What closes one and what mutes its app show under the pointer alone.
        func picture(_ on: String?) -> Data? {
            Painter.picture(width: Draw.usual.w, height: Draw.usual.h, theme: host.theme) { p in
                p.hovered = on.map(Action.init(parsing:))
                panel.draw(p, Rect(x: 0, y: 0, w: Draw.usual.w, h: Draw.usual.h))
            }.image?.dataProvider?.data as Data?
        }
        let row = picture("notice.row:14"), cross = picture("notice.close:14"), bell = picture("notice.mute:14")
        #expect(row != picture(nil) && cross != row && bell != row)
        #expect(picture("notice.mute:11") != picture("notice.mute:12"), "two of one app: only the one pointed at shows its buttons")
        // Closing one takes it off the list; the centre is never told.
        #expect(Draw.click(panel, p, "notice.close:14"))
        #expect(panel.debugState()["count"] as? Int == 3)
        source.say()
        panel.settle.flush()
        #expect(panel.debugState()["count"] as? Int == 3, "it stays closed while the centre still holds it")
        // The bell mutes an app, and unmutes it.
        #expect(Draw.click(panel, p, "notice.mute:11"))
        #expect(host.sets.last == "notifications.mute=[\"Mail\", \"Chat\"]")
        Draw.panel(panel, "notifications/muted")
        panel.act(Action("notice.mute", "13"))
        #expect(host.sets.last == "notifications.mute=[\"Chat\"]")
        panel.scrolled(dy: -200, x: 0, y: 0)
        Draw.panel(panel, "notifications/scrolled")
        // "Clear all" asks once more.
        panel.scrolled(dy: 400, x: 0, y: 0)
        p = Draw.panel(panel, "notifications/before-clear")
        #expect(Draw.click(panel, p, "notice.clear"))
        #expect(panel.debugState()["count"] as? Int == 3)
        p = Draw.panel(panel, "notifications/clear-asked")
        #expect(Draw.click(panel, p, "notice.clear"))
        #expect(panel.debugState()["count"] as? Int == 0)
        Draw.panel(panel, "notifications/caught-up")
        Draw.panel(panel, "notifications/caught-up-narrow", w: Draw.narrow.w)
        // No popups when they are switched off.
        host.setConfig(table: "popups", key: "notifications", value: "false")
        source.answer = .success(NotificationsTab.some(now) + [Notice(id: 20, appID: "com.example.calendar", app: "Calendar", title: "Review", body: "", at: now + 5)])
        panel.closed()
        source.say()
        panel.settle.flush()
        #expect(host.popups.count == 1)
        #expect(panel.badge == 1)
        panel.stop()
    }

    /// The centre's database as macOS lays it out, with made-up records.
    static func database(_ url: URL, records: [(id: Int, app: String, plist: [String: Any]?, delivered: Double?)]) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        sqlite3_exec(db, "CREATE TABLE app (app_id INTEGER PRIMARY KEY, identifier VARCHAR, badge INTEGER NULL);", nil, nil, nil)
        sqlite3_exec(db, """
        CREATE TABLE record (rec_id INTEGER PRIMARY KEY, app_id INTEGER, uuid BLOB, data BLOB, request_date REAL, request_last_date REAL,
                             delivered_date REAL, presented Bool, style INTEGER, snooze_fire_date REAL);
        """, nil, nil, nil)
        var apps: [String] = []
        for r in records {
            if !apps.contains(r.app) {
                apps.append(r.app)
                sqlite3_exec(db, "INSERT INTO app (app_id, identifier) VALUES (\(apps.count), '\(r.app)');", nil, nil, nil)
            }
            var statement: OpaquePointer?
            sqlite3_prepare_v2(db, "INSERT INTO record (rec_id, app_id, data, delivered_date) VALUES (?, ?, ?, ?);", -1, &statement, nil)
            sqlite3_bind_int64(statement, 1, Int64(r.id))
            sqlite3_bind_int64(statement, 2, Int64(apps.firstIndex(of: r.app)! + 1))
            let data = r.plist.map { try! PropertyListSerialization.data(fromPropertyList: $0, format: .binary, options: 0) } ?? Data("not a plist".utf8)
            _ = data.withUnsafeBytes { sqlite3_bind_blob(statement, 3, $0.baseAddress, Int32(data.count), unsafeBitCast(-1, to: sqlite3_destructor_type.self)) }
            if let d = r.delivered { sqlite3_bind_double(statement, 4, d) } else { sqlite3_bind_null(statement, 4) }
            sqlite3_step(statement)
            sqlite3_finalize(statement)
        }
    }

    @Test func theCentresDatabaseIsReadWithoutBeingChanged() throws {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-notices-\(UUID().uuidString.prefix(6))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("db")
        try NotificationsTab.database(file, records: [
            (1, "com.example.chat", ["app": "com.example.chat", "date": 700_000_000.0, "req": ["titl": "Sam", "subt": "Lunch?", "body": "At one?"]], 700_000_050),
            (2, "_system_center_:com.example.tool", ["req": ["body": "Backup finished"]], 700_000_100),
            (3, "com.example.chat", nil, 700_000_200),
            (4, "com.example.chat", ["req": [:] as [String: Any]], 700_000_300),
            (5, "com.example.mail", ["date": 700_000_400.0, "req": ["titl": "Invoice"]], nil),
        ])
        let before = try Data(contentsOf: file)
        let source = MacNotices(file: file)
        let list = try source.read().get()
        #expect(list.map(\.id).sorted() == [1, 2, 5], "one that is no list of words, and one without words, are left out")
        let chat = try #require(list.first { $0.id == 1 })
        #expect(chat.title == "Sam" && chat.body == "Lunch?\nAt one?" && chat.appID == "com.example.chat")
        #expect(chat.at == 1_678_307_250.0)
        #expect(list.first { $0.id == 2 }?.appID == "com.example.tool")
        #expect(list.first { $0.id == 2 }?.app == "Tool", "an app this Mac doesn't have is named after its identifier")
        #expect(list.first { $0.id == 5 }?.at == 1_678_307_600.0)
        #expect(try Data(contentsOf: file) == before, "the file is as it was")
        // The file is opened for reading only: nothing can be written through it.
        #expect(MacNotices.plain("_system_center_:com.apple.battery-monitor") == "com.apple.battery-monitor")
        // A file that isn't there, and one that is no such database.
        if case .failure(let why) = MacNotices(file: folder.appendingPathComponent("none")).read() { #expect(why == .needsAccess) } else { Issue.record("read a file that isn't there") }
        let other = folder.appendingPathComponent("other")
        var db: OpaquePointer?
        sqlite3_open(other.path, &db)
        sqlite3_exec(db, "CREATE TABLE something (x INTEGER);", nil, nil, nil)
        sqlite3_close(db)
        if case .failure(let why) = MacNotices(file: other).read() { #expect(why == .unreadable) } else { Issue.record("read another database as the centre's") }
        // One that can be read only in part: half a list would look like the whole.
        let torn = folder.appendingPathComponent("torn")
        try Self.database(torn, records: (1...200).map { ($0, "com.example.mail", ["req": ["titl": String(repeating: "Invoice \($0) ", count: 40)]], Double($0)) })
        let hole = try FileHandle(forWritingTo: torn)
        hole.seek(toFileOffset: hole.seekToEndOfFile() / 2)
        hole.write(Data(repeating: 0xFF, count: 16 * 1024))
        hole.closeFile()
        if case .failure(let why) = MacNotices(file: torn).read() { #expect(why == .unreadable) } else { Issue.record("half a list taken for the whole") }
        try Data("plain text".utf8).write(to: folder.appendingPathComponent("text"))
        if case .success = MacNotices(file: folder.appendingPathComponent("text")).read() { Issue.record("read a text file as the centre's") }
    }

    /// A made-up file in a temporary folder: never the real centre.
    @Test func theWatchFollowsAFileThatWasReplacedOrIsAwayForAWhile() throws {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-watch-\(UUID().uuidString.prefix(6))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("db")
        try Data("one".utf8).write(to: file)
        let queue = DispatchQueue(label: "condu.test.watch")
        let source = MacNotices(file: file, settle: 0.05, queue: queue)
        var told = 0
        source.watch { told += 1 }
        defer { source.unwatch() }
        // `told` is only changed on `queue`; reading it through the queue waits for what came before.
        func count() -> Int { queue.sync { told } }
        func wait(_ s: Double = 0.4) { Thread.sleep(forTimeInterval: s) }
        func append() throws {
            let h = try FileHandle(forWritingTo: file)
            h.seekToEndOfFile()
            h.write(Data("more".utf8))
            try h.close()
        }
        try append()
        wait()
        #expect(count() >= 1)
        // macOS replaces the file: it is said, and the new one is watched.
        try FileManager.default.removeItem(at: file)
        wait()
        #expect(count() >= 2, "the deletion is told")
        try Data("two".utf8).write(to: file)
        wait()
        let afterReplace = count()
        try append()
        wait()
        #expect(count() > afterReplace, "a change of the new file is noticed")
        // Away for a while, then back.
        try FileManager.default.removeItem(at: file)
        wait(0.3)
        try Data("three".utf8).write(to: file)
        wait(0.6)
        let before = count()
        try append()
        wait()
        #expect(count() > before, "a file that came back late is watched again")
    }
}

extension FakeHost {
    @discardableResult
    func fakeMusic() -> ScriptedMusic {
        let m = ScriptedMusic()
        services.slots["music"] = m as MusicSource
        return m
    }
}

@Suite struct MusicTab {
    static func playing(_ player: MusicPlayer = .music, title: String = "Paper Boats", artist: String = "The Lanterns", pos: Int = 61_000, playing: Bool = true) -> Track {
        var t = Track(player: player)
        t.title = title
        t.artist = artist
        t.album = "Low Tide"
        t.durationMs = 214_000
        t.positionMs = pos
        t.playing = playing
        t.volume = 70
        if player == .spotify { t.artAddress = "https://i.scdn.co/image/cover1" }
        return t
    }

    static let notice: [String: Any] = ["Player State": "Playing", "Name": "Paper Boats", "Artist": "The Lanterns", "Album": "Low Tide", "Total Time": 214_000]
    static let lrc = "[00:10.00]The harbour lights are low\\n[00:58.00]Paper boats on the evening tide\\n[01:06.00]Carry what I could not say\\n[01:20.00]All the way home"

    func made(_ host: FakeHost) -> (MusicPanel, ScriptedMusic) {
        let source = host.fakeMusic()
        source.art = Draw.photo("aurora") ?? landscapeJPEG(300, 300, hue: 200, seed: 3)
        let panel = MusicPanel(host: host)
        panel.start()
        return (panel, source)
    }

    @Test func macOSAsksOnlyAfterTheButtonAndNeverBecauseTheIslandOpened() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let (panel, source) = made(host)
        source.players = [.music]
        source.permissions[.music] = .unasked
        source.answers[.music] = .track(MusicTab.playing())
        // What an earlier Condu kept about the players is cleared away.
        #expect(!FileManager.default.fileExists(atPath: host.gate.dataDir.appendingPathComponent("music.json").path))
        #expect(source.watched)
        // The player's own notice says what plays: that needs no question and no permission.
        source.say(.music, MusicTab.notice)
        var state = panel.debugState()
        #expect(state["title"] as? String == "Paper Boats" && state["playing"] as? Bool == true)
        #expect(source.asked.isEmpty, "nothing was asked of the player")
        #expect(state["waiting"] as? Int == 1 && state["cover"] as? Bool == false)
        #expect(host.liveChanges == 1, "the closed island shows that something plays")
        // Nor does opening the tab: the island opens on the tab used last, whatever the user came for.
        panel.opened()
        #expect(source.asked.isEmpty && source.requested.isEmpty)
        var p = Draw.panel(panel, "music/may-i")
        Draw.panel(panel, "music/may-i-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "music/may-i-light", theme: light)
        inTurkish {
            Draw.panel(panel, "tr/music-may-i")
            Draw.panel(panel, "tr/music-may-i-narrow", w: Draw.narrow.w)
        }
        // The button does, and once it is allowed the player is asked for the rest.
        #expect(Draw.click(panel, p, "music.ask:music"))
        state = panel.debugState()
        #expect(source.requested == [.music])
        #expect(source.asked == [.music], "and only the one that runs: nothing is said to a player that isn't open")
        #expect(state["waiting"] as? Int == 0 && state["cover"] as? Bool == true && state["volume"] as? Int == 70)
        #expect(state["every"] as? Double == 0.5)
        #expect(!FileManager.default.fileExists(atPath: host.gate.dataDir.appendingPathComponent("music.json").path), "nothing is remembered: macOS knows")
        panel.closed()
        #expect(panel.debugState()["every"] as? Double == 3, "closed, only the island's edge moves on, now and then")
        // From now on a new song is asked about by itself, for its cover.
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide", pos: 0))
        source.say(.music, ["Player State": "Playing", "Name": "Low Tide", "Artist": "The Lanterns", "Album": "Low Tide", "Total Time": 214_000])
        #expect(source.asked.count == 2)
        // Condu was rebuilt, and macOS has forgotten: a new song with the island closed asks nothing.
        source.permissions[.music] = .unasked
        source.say(.music, MusicTab.notice)
        #expect(source.asked.count == 2 && source.requested.count == 1 && panel.debugState()["waiting"] as? Int == 1)
        // One of the player's buttons is as good as "Allow…", and is done once the user has said yes.
        panel.opened()
        p = Draw.panel(panel, "music/may-i-again")
        #expect(Draw.click(panel, p, "music.next"))
        #expect(source.requested.count == 2 && source.sent == ["music next"])
        #expect(source.surprises == 0, "macOS never asked out of nowhere")
        // The player stops, or is quit: nothing plays.
        source.say(.music, ["Player State": "Stopped"])
        #expect(panel.debugState()["players"] as? Int == 0)
        #expect(!panel.isLive)
        panel.stop()
        #expect(!source.watched)
    }

    @Test func drawsASongWithItsCoverTheSeekLineAndTheButtons() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        panel.opened()
        Draw.panel(panel, "music/nothing")
        Draw.panel(panel, "music/nothing-narrow", w: Draw.narrow.w)
        // A player that is on this Mac can be opened from here, and only one that is.
        source.apps = [.music: URL(fileURLWithPath: "/Applications/Player.app")]
        let quiet = Draw.panel(panel, "music/nothing-open")
        #expect(quiet?.edge == nil && !Draw.click(panel, quiet, "music.open:spotify"))
        #expect(Draw.click(panel, quiet, "music.open:music") && host.opened.map(\.path) == ["/Applications/Player.app"])
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        var p = Draw.panel(panel, "music/playing")
        Draw.panel(panel, "music/playing-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "music/playing-light", theme: light)
        // The island's edge says how far the song is: a minute and a second of 3:34.
        #expect(abs((p?.edge?.value ?? 0) - 61.0 / 214) < 0.01 && p?.edge?.action == Action("music.seek"))
        // The time moves on by itself.
        TestClock.advance(minutes: 0.5)
        #expect(abs((panel.debugState()["positionMs"] as? Int ?? 0) - 91_000) < 300)
        // Pause shows at once, and is said to the player.
        #expect(Draw.click(panel, p, "music.play"))
        #expect(source.sent == ["music playPause"])
        #expect(panel.debugState()["playing"] as? Bool == false)
        p = Draw.panel(panel, "music/paused")
        Draw.panel(panel, "music/paused-narrow", w: Draw.narrow.w)
        inTurkish {
            Draw.panel(panel, "tr/music-paused")
            Draw.panel(panel, "tr/music-paused-narrow", w: Draw.narrow.w)
        }
        #expect(Draw.click(panel, p, "music.next") && Draw.click(panel, p, "music.prev"))
        #expect(source.sent == ["music playPause", "music next", "music previous"])
        // The seek line: the song moves when the line is let go, not while it is dragged.
        let seek = p?.hits.region(for: Action("music.seek"))
        if let r = seek?.rect {
            let x = r.x + r.w * 0.5
            panel.press(Press(action: Action("music.seek"), phase: .down, x: x, y: r.midY, rect: r))
            #expect(source.sent.count == 3)
            Draw.panel(panel, "music/seeking")
            panel.press(Press(action: Action("music.seek"), phase: .up, x: x, y: r.midY, rect: r))
            #expect(source.sent.last == "music seek 107")
            #expect(abs((panel.debugState()["positionMs"] as? Int ?? 0) - 107_000) < 300)
        } else {
            Issue.record("no seek line")
        }
        let volume = p?.hits.region(for: Action("music.volume"))
        if let r = volume?.rect {
            panel.press(Press(action: Action("music.volume"), phase: .up, x: r.x + r.w * 0.25, y: r.midY, rect: r))
            #expect(source.sent.last == "music volume 25")
            #expect(panel.debugState()["volume"] as? Int == 25)
        } else {
            Issue.record("no volume line")
        }
        // Long names and a song without a length.
        var long = MusicTab.playing(title: "A Very Long Song Title That Goes On And On Until It No Longer Fits (Live at the Harbour, Remastered)",
                                    artist: "The Lanterns and the Harbour Lights Orchestra with Friends")
        long.durationMs = 0
        long.volume = nil
        source.answers[.music] = .track(long)
        panel.opened()
        Draw.panel(panel, "music/long")
        Draw.panel(panel, "music/long-narrow", w: Draw.narrow.w)
        panel.stop()
    }

    @Test func theLineBeingSungShowsWhenLyricsAreSwitchedOn() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[music]\nlyrics = true\n")
        let net = host.fakeNet { $0.contains("/api/get?") ? Data(#"{"syncedLyrics":"\#(MusicTab.lrc)"}"#.utf8) : nil }
        let (panel, source) = made(host)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        #expect(net.asked.count == 1 && net.hosts == ["lrclib.net"])
        #expect(net.asked.first?.contains("track_name=Paper%20Boats") == true)
        var state = panel.debugState()
        #expect(state["lyrics"] as? Int == 4 && state["line"] as? Int == 1)
        Draw.panel(panel, "music/lyrics")
        Draw.panel(panel, "music/lyrics-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "music/lyrics-light", theme: light)
        TestClock.advance(minutes: 0.1)
        #expect(panel.debugState()["line"] as? Int == 2, "the line follows the song")
        // The same song again is not asked for again.
        panel.closed()
        panel.opened()
        #expect(net.asked.count == 1)
        // A song the service doesn't know.
        source.answers[.music] = .track(MusicTab.playing(title: "Unheard"))
        net.answers = { _ in Data("[]".utf8) }
        panel.opened()
        state = panel.debugState()
        #expect(state["lyrics"] as? Int == 0)
        Draw.panel(panel, "music/no-lyrics")
        inTurkish { Draw.panel(panel, "tr/music-no-lyrics-narrow", w: Draw.narrow.w) }
        panel.stop()
    }

    @Test func lyricsThatDidNotComeAreAskedForAgainWhenTheTabIsOpened() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[music]\nlyrics = true\n")
        var up = false
        let net = host.fakeNet { _ in up ? Data(#"{"syncedLyrics":"\#(MusicTab.lrc)"}"#.utf8) : nil }
        let (panel, source) = made(host)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        #expect(panel.debugState()["lyrics"] as? Int == 0)
        // Once: not at every notice, nor at every change in the settings.
        let asked = net.asked.count
        source.say(.music, MusicTab.notice)
        host.setConfig(table: "music", key: "player", value: "\"music\"")
        panel.configChanged()
        #expect(asked > 0 && net.asked.count == asked)
        up = true
        panel.closed()
        panel.opened()
        #expect(panel.debugState()["lyrics"] as? Int == 4, "the service was only down")
        // A song that comes round again needs no request.
        net.forget()
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide"))
        panel.opened()
        #expect(net.asked.count == 1)
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        #expect(net.asked.count == 1 && panel.debugState()["lyrics"] as? Int == 4)
        panel.stop()
    }

    @Test func anAnswerForTheSongBeforeIsNotShownWithTheNextOne() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[music]\nlyrics = true\n")
        let net = host.fakeNet { $0.contains("Paper") ? Data(#"{"syncedLyrics":"\#(MusicTab.lrc)"}"#.utf8) : nil }
        let held = HeldWork(host)
        let (panel, source) = made(host)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        panel.opened()
        source.answers[.music] = .track(MusicTab.playing(title: "Unheard"))
        source.say(.music, MusicTab.notice.merging(["Name": "Unheard"]) { _, b in b })
        held.release()
        #expect(net.asked.filter { $0.contains("Paper") }.count == 1, "asked for once, though the tab was opened twice")
        #expect(panel.debugState()["lyrics"] as? Int == 0, "Unheard has none, whatever came for Paper Boats")
        panel.stop()
    }

    @Test func noLyricsAreAskedForWhileTheIslandIsClosed() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[music]\nlyrics = true\n")
        host.isOpen = false
        let net = host.fakeNet { $0.contains("/api/get?") ? Data(#"{"syncedLyrics":"\#(MusicTab.lrc)"}"#.utf8) : nil }
        let (panel, source) = made(host)
        source.players = [.music]
        for name in ["Low Tide", "Lighthouse", "Paper Boats"] {
            source.answers[.music] = .track(MusicTab.playing(title: name))
            source.say(.music, MusicTab.notice.merging(["Name": name]) { _, b in b })
        }
        #expect(net.asked.isEmpty, "nobody sees them: \(net.asked.count) requests")
        panel.opened()
        #expect(net.asked.count == 1 && net.asked.first?.contains("track_name=Paper%20Boats") == true, "only for the song on view")
        #expect(panel.debugState()["lyrics"] as? Int == 4)
        // Open, the next song's are asked for as it begins; closed, no more.
        source.answers[.music] = .track(MusicTab.playing(title: "Lighthouse"))
        source.say(.music, MusicTab.notice.merging(["Name": "Lighthouse"]) { _, b in b })
        #expect(net.asked.count == 2)
        panel.closed()
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide"))
        source.say(.music, MusicTab.notice.merging(["Name": "Low Tide"]) { _, b in b })
        #expect(net.asked.count == 2)
        panel.stop()
    }

    @Test func noLyricsAreAskedForWhileTheyAreSwitchedOff() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet { _ in nil }
        let (panel, source) = made(host)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        source.say(.music, MusicTab.notice)
        #expect(net.asked.isEmpty)
        panel.stop()
    }

    @Test func theNextSongShowsWithItsCoverWithoutTheTabBeingOpenedAgain() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        #expect(panel.debugState()["cover"] as? Bool == true)
        // The player's notice doesn't come (it was held back by macOS): the button looks by itself.
        panel.act(Action("music.next"))
        #expect(!panel.lookForChange(), "the player still names the song before")
        #expect(panel.debugState()["title"] as? String == "Paper Boats")
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide", pos: 0))
        source.art = landscapeJPEG(300, 300, hue: 20, seed: 9)
        #expect(panel.lookForChange())
        #expect(panel.debugState()["title"] as? String == "Low Tide" && panel.debugState()["cover"] as? Bool == true)
        Draw.panel(panel, "music/next-song")
        // The notice comes, but asked at once the player still gives the old song: the notice is believed.
        let asked = source.asked.count
        source.say(.music, ["Player State": "Playing", "Name": "Lighthouse", "Artist": "The Lanterns", "Album": "Low Tide", "Total Time": 200_000])
        #expect(source.asked.count == asked + 1)
        #expect(panel.debugState()["title"] as? String == "Lighthouse" && panel.debugState()["cover"] as? Bool == false, "never the cover of another song")
        source.answers[.music] = .track(MusicTab.playing(title: "Lighthouse", pos: 800))
        #expect(panel.lookForChange())
        #expect(panel.debugState()["cover"] as? Bool == true)
        panel.stop()
        #expect(source.surprises == 0)
    }

    @Test func thePlayersAreAskedOnlyAfterTheIslandHasOpened() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let work = Work.inline
        var later: [() -> Void] = [], waited: [TimeInterval] = []
        work.main = { later.append($0) }
        work.pause = { waited.append($0) }
        host.services.slots["work"] = work
        func goOn() {
            let now = later
            later = []
            now.forEach { $0() }
        }
        let (panel, source) = made(host)
        // What it looks for when it starts: no player runs yet.
        goOn()
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        #expect(source.asked.isEmpty, "a player's answer would hold up the island before it is drawn")
        goOn()
        #expect(source.asked == [.music] && panel.debugState()["title"] as? String == "Paper Boats")
        #expect(waited.isEmpty, "with no song to show the player is asked at once")
        goOn()
        panel.closed()
        // A song is there to be drawn: the player's own word on it can wait until nothing moves.
        panel.opened()
        #expect(source.asked.count == 1 && waited == [0.4])
        goOn()
        #expect(source.asked.count == 2)
        // Closed again before that: nobody is asked.
        panel.closed()
        panel.opened()
        panel.closed()
        goOn()
        #expect(source.asked.count == 2 && source.surprises == 0)
        panel.stop()
    }

    @Test func aPlayerThatDoesNotAnswerKeepsItsSong() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        func title() -> String? { panel.debugState()["title"] as? String }
        func cover() -> Bool? { panel.debugState()["cover"] as? Bool }
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        // Busy for a moment: what it said last still holds.
        source.answers[.music] = .noAnswer
        panel.opened()
        #expect(title() == "Paper Boats" && panel.isLive && cover() == true)
        panel.act(Action("music.play"))
        #expect(source.sent.isEmpty && panel.isLive, "the button wasn't taken, and nothing is shown as done")
        // Another song in its notice: it shows at once, and the player is asked again for the rest.
        source.say(.music, MusicTab.notice.merging(["Name": "Lighthouse"]) { _, b in b })
        #expect(title() == "Lighthouse" && cover() == false)
        #expect(!panel.lookForChange(), "still no answer: looked for once more later")
        #expect(title() == "Lighthouse")
        source.answers[.music] = .track(MusicTab.playing(title: "Lighthouse", pos: 800))
        #expect(panel.lookForChange() && cover() == true)
        // Only a player that says it has stopped has nothing to show.
        source.answers[.music] = .nothing
        panel.opened()
        #expect(title() == nil && !panel.isLive)
        // The first song it is heard with, too.
        source.answers[.music] = .noAnswer
        source.say(.music, MusicTab.notice)
        #expect(title() == "Paper Boats" && cover() == false)
        source.answers[.music] = .track(MusicTab.playing())
        #expect(panel.lookForChange() && cover() == true)
        panel.stop()
    }

    @Test func whatAPlayerSaysIsToldFromNoAnswer() {
        let song: [Any] = ["playing", 61.0, 214.0, 70.0, "Paper Boats", "The Lanterns", "Low Tide"]
        #expect(MacMusic.answer(song, error: 0, from: .music) != .nothing)
        #expect(MacMusic.answer(["stopped"], error: 0, from: .music) == .nothing)
        #expect(MacMusic.answer(nil, error: -1743, from: .music) == .notAllowed)
        // Took too long; has no song to name just now; said something else.
        #expect(MacMusic.answer(nil, error: -1712, from: .music) == .noAnswer)
        #expect(MacMusic.answer(nil, error: -1728, from: .spotify) == .noAnswer)
        #expect(MacMusic.answer([], error: 0, from: .spotify) == .noAnswer)
    }

    /// The real questions, sent to this very process instead of a player: nobody has to allow that.
    @Test func aPlayerIsAskedForEverythingAwayFromTheMainThread() {
        final class Player: NSObject {
            var state = "kPSP", error: Int32 = 0
            var asked: [String] = [], onMain = false
            @objc func get(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
                func four(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
                func text(_ c: OSType) -> String { String(decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: c >> $0) }, as: UTF8.self) }
                onMain = onMain || Thread.isMainThread
                guard let what = event.paramDescriptor(forKeyword: keyDirectObject), let name = what.forKeyword(four("seld"))?.typeCodeValue else { return }
                // "current track" is asked for once; what belongs to a song is asked of the one that came back.
                let ofSong = what.forKeyword(four("from"))?.forKeyword(four("seld"))?.stringValue == "song 1"
                asked.append(text(name) + (ofSong ? " of song 1" : ""))
                guard error == 0 else { return reply.setParam(NSAppleEventDescriptor(int32: error), forKeyword: four("errn")) }
                let song = NSAppleEventDescriptor.record()
                for (key, value) in [("want", NSAppleEventDescriptor(typeCode: four("cTrk"))), ("form", NSAppleEventDescriptor(enumCode: four("ID  "))),
                                     ("seld", NSAppleEventDescriptor(string: "song 1")), ("from", NSAppleEventDescriptor.null())] {
                    song.setDescriptor(value, forKeyword: four(key))
                }
                let answers: [String: NSAppleEventDescriptor?] = [
                    "pPlS": NSAppleEventDescriptor(enumCode: four(state)), "pTrk": song.coerce(toDescriptorType: four("obj ")),
                    "pPos": NSAppleEventDescriptor(double: 61.5), "pDur": NSAppleEventDescriptor(int32: 214_000), "pVol": NSAppleEventDescriptor(int32: 70),
                    "pnam": NSAppleEventDescriptor(string: "July"), "pArt": NSAppleEventDescriptor(string: "Ada"), "pAlb": NSAppleEventDescriptor(string: "Months"),
                    "aUrl": NSAppleEventDescriptor(string: "https://i.scdn.co/image/cover1"),
                ]
                if let answer = answers[text(name)] ?? nil { reply.setParam(answer, forKeyword: keyDirectObject) }
            }
        }
        let player = Player(), events = NSAppleEventManager.shared()
        events.setEventHandler(player, andSelector: #selector(Player.get(_:reply:)), forEventClass: AEEventClass(kAECoreSuite), andEventID: AEEventID(kAEGetData))
        defer { events.removeEventHandler(forEventClass: AEEventClass(kAECoreSuite), andEventID: AEEventID(kAEGetData)) }
        func ask(_ which: MusicPlayer) -> MusicAnswer {
            player.asked = []
            var answer: MusicAnswer?
            MacMusic.ask(which, at: .currentProcess()) {
                #expect(Thread.isMainThread, "the tab is told where it lives")
                answer = $0
            }
            let until = Date().addingTimeInterval(5)
            while answer == nil, Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            return answer ?? .notRunning
        }
        guard case .track(let t) = ask(.spotify) else { Issue.record("no song"); return }
        #expect(!player.onMain, "the island would stand still until the player has answered")
        #expect(player.asked == ["pPlS", "pTrk", "pPos", "pDur of song 1", "pVol", "pnam of song 1", "pArt of song 1", "pAlb of song 1", "aUrl of song 1"])
        #expect(t.playing && t.title == "July" && t.artist == "Ada" && t.album == "Months" && t.artAddress == "https://i.scdn.co/image/cover1")
        #expect(t.positionMs == 61_500 && t.durationMs == 214_000 && t.volume == 70)
        // Music's songs have no such address.
        player.state = "kPSp"
        guard case .track(let m) = ask(.music) else { Issue.record("no song"); return }
        #expect(!m.playing && m.durationMs == 214_000_000 && !player.asked.contains("aUrl of song 1"))
        player.state = "kPSS"
        #expect(ask(.music) == .nothing && player.asked == ["pPlS"])
        // It says no, or has nothing to say: not asked further.
        player.error = -1743
        #expect(ask(.spotify) == .notAllowed && player.asked == ["pPlS"])
        player.error = -1728
        #expect(ask(.spotify) == .noAnswer)
    }

    /// The real buttons and the real Dark mode switch, sent to this very process: what arrives is what the apps' dictionaries name.
    @Test func aButtonIsOneEventSentAwayFromTheMainThread() {
        final class App: NSObject {
            var heard: [String] = [], error: Int32 = 0, onMain = false
            @objc func take(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
                func four(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
                func text(_ c: OSType) -> String { String(decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: c >> $0) }, as: UTF8.self) }
                onMain = onMain || Thread.isMainThread
                var said = text(event.eventClass) + text(event.eventID)
                var what = event.paramDescriptor(forKeyword: four("----"))
                while let w = what, let name = w.forKeyword(four("seld"))?.typeCodeValue, name != 0 {
                    said += " " + text(name)
                    what = w.forKeyword(four("from"))
                }
                if let v = event.paramDescriptor(forKeyword: four("data")) {
                    said += v.descriptorType == typeIEEE64BitFloatingPoint ? " \(v.doubleValue)" : v.descriptorType == typeSInt32 ? " \(v.int32Value)" : " \(v.booleanValue)"
                }
                heard.append(said)
                if error != 0 { reply.setParam(NSAppleEventDescriptor(int32: error), forKeyword: four("errn")) }
            }
        }
        func four(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
        let app = App(), events = NSAppleEventManager.shared()
        let kinds = [("core", "setd")] + ["hook", "spfy"].flatMap { suite in ["PlPs", "Next", "Prev"].map { (suite, $0) } }
        for (suite, event) in kinds { events.setEventHandler(app, andSelector: #selector(App.take(_:reply:)), forEventClass: four(suite), andEventID: four(event)) }
        defer { for (suite, event) in kinds { events.removeEventHandler(forEventClass: four(suite), andEventID: four(event)) } }
        func wait(_ start: (@escaping (Bool) -> Void) -> Void) -> Bool? {
            var answer: Bool?
            start {
                #expect(Thread.isMainThread)
                answer = $0
            }
            let until = Date().addingTimeInterval(5)
            while answer == nil, Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            return answer
        }
        for (player, commands) in [(MusicPlayer.music, [MusicCommand.playPause, .next, .previous]), (.spotify, [.playPause, .next, .previous, .seek(12.5), .seek(-3), .volume(250)])] {
            for c in commands { #expect(wait { MacMusic.send(c, to: player, at: .currentProcess(), $0) } == true) }
        }
        #expect(app.heard == ["hookPlPs", "hookNext", "hookPrev", "spfyPlPs", "spfyNext", "spfyPrev", "coresetd pPos 12.5", "coresetd pPos 0.0", "coresetd pVol 100"])
        app.heard = []
        func dark(_ on: Bool) -> Bool? {
            wait { done in
                DispatchQueue.global().async {
                    let ok = MacAppearance.setDark(on, at: .currentProcess())
                    DispatchQueue.main.async { done(ok) }
                }
            }
        }
        #expect(dark(true) == true && dark(false) == true)
        #expect(app.heard == ["coresetd thme aprp true", "coresetd thme aprp false"])
        // The app says no.
        app.error = -1743
        #expect(wait { MacMusic.send(.next, to: .music, at: .currentProcess(), $0) } == false && dark(true) == false)
        #expect(!app.onMain)
    }

    @Test func aButtonShowsAtOnceAndIsTakenBackWhenThePlayerDidNotTakeIt() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        var song = Track(player: .music)
        (song.title, song.artist, song.durationMs, song.positionMs, song.playing) = ("Paper Boats", "The Lanterns", 214_000, 60_000, true)
        source.players = [.music]
        source.answers = [.music: .track(song)]
        panel.start()
        panel.opened()
        source.slow = true
        func playing() -> Bool? { panel.debugState()["playing"] as? Bool }
        #expect(playing() == true)
        panel.act(Action("music.play"))
        #expect(playing() == false && source.sent == ["music playPause"], "the player's answer is still on its way")
        source.late.removeFirst()()
        #expect(playing() == false)
        // Not taken: as before, and the player is asked how things are.
        source.answers = [.music: .noAnswer]
        let asked = source.asked.count
        panel.act(Action("music.play"))
        #expect(playing() == true)
        source.late.removeFirst()()
        #expect(playing() == false && source.asked.count == asked + 1)
        // Two presses before the first is answered: what the second one did stands.
        source.answers = [.music: .track(song)]
        source.late = []
        panel.act(Action("music.play"))
        panel.act(Action("music.play"))
        while !source.late.isEmpty { source.late.removeFirst()() }
        #expect(playing() == false)
        panel.closed()
        panel.stop()
    }

    @Test func whatHappensWhileAPlayerIsStillAnsweringIsNotUndoneByItsAnswer() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        func state(_ key: String) -> String { panel.debugState()[key].map { "\($0)" } ?? "" }
        func song(_ name: String, _ state: String = "Playing") -> [String: Any] { MusicTab.notice.merging(["Name": name, "Player State": state]) { _, b in b } }
        func goOn() {
            while !source.late.isEmpty { source.late.removeFirst()() }
        }
        source.players = [.music]
        source.slow = true
        source.answers[.music] = .track(MusicTab.playing())
        // Named by its notice, a song shows before the player has answered, and is asked about once.
        source.say(.music, song("Paper Boats"))
        #expect(state("title") == "Paper Boats" && state("cover") == "false" && source.late.count == 1)
        goOn()
        #expect(state("cover") == "true" && state("volume") == "70")
        // Paused before the answer to another song is there: it stays paused, and the rest is still found out.
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide"))
        source.say(.music, song("Low Tide"))
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide", playing: false))
        source.say(.music, song("Low Tide", "Paused"))
        source.late.removeFirst()()
        #expect(state("playing") == "false", "the answer is from before")
        goOn()
        #expect(state("playing") == "false" && state("cover") == "true")
        // The same with the tab's own button.
        panel.opened()
        panel.act(Action("music.play"))
        source.answers[.music] = .track(MusicTab.playing(title: "Low Tide"))
        source.late.removeFirst()()
        #expect(state("playing") == "true")
        goOn()
        #expect(state("playing") == "true")
        panel.closed()
        // Two songs on: the answer about the first doesn't come back over the second.
        source.answers[.music] = .track(MusicTab.playing(title: "Lighthouse"))
        source.say(.music, song("Lighthouse"))
        source.answers[.music] = .track(MusicTab.playing(title: "Unheard"))
        source.say(.music, song("Unheard"))
        source.late.removeFirst()()
        #expect(state("title") == "Unheard" && source.late.count == 1)
        goOn()
        #expect(state("title") == "Unheard" && state("cover") == "true")
        // Quit while it is asked: its answer doesn't bring the song back.
        panel.opened()
        source.players = []
        source.say(.music, ["Player State": "Stopped"])
        goOn()
        #expect(state("players") == "0" && !panel.isLive)
        panel.stop()
    }

    /// The real listener, with a notice name of the test's own. macOS holds
    /// notices back from an app that was in front once; that is set by hand here.
    @Test func aPlayersNoticeArrivesAlsoWhenCondusTurnInFrontIsOver() {
        let centre = DistributedNotificationCenter.default()
        let name = "dev.condu.test.\(UUID().uuidString)"
        let was = centre.suspended
        centre.suspended = true
        defer { centre.suspended = was }
        let music = MacMusic(notices: [.spotify: name])
        var heard: [(MusicPlayer, String)] = []
        music.watch { heard.append(($0, $1["Name"] as? String ?? "")) }
        centre.postNotificationName(NSNotification.Name(name), object: nil, userInfo: ["Name": "Made Up"], deliverImmediately: false)
        let until = Date().addingTimeInterval(2)
        while heard.isEmpty, Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        #expect(heard.count == 1 && heard.first?.0 == .spotify && heard.first?.1 == "Made Up")
        music.unwatch()
    }

    @Test func withoutTheAutomationPermissionTheTabSaysHowToAllowIt() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        source.players = [.spotify]
        source.permissions[.spotify] = .unasked
        source.reply = .refused
        panel.opened()
        // Nothing heard from it yet: the tab offers to ask.
        let q = Draw.panel(panel, "music/may-i-nothing")
        Draw.panel(panel, "music/may-i-nothing-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/music-may-i-nothing-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, q, "music.ask:spotify"))
        #expect(source.requested == [.spotify] && source.asked.isEmpty && source.surprises == 0)
        #expect(panel.debugState()["refused"] as? Int == 1)
        var p = Draw.panel(panel, "music/not-allowed")
        Draw.panel(panel, "music/not-allowed-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/music-not-allowed-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, p, "music.allow"))
        #expect(host.opened.map(\.absoluteString) == ["x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"])
        // What the player's notice says still shows; the buttons can't reach the player.
        source.say(.spotify, ["Player State": "Playing", "Name": "July", "Artist": "Ada", "Album": "Months", "Duration": 180_000, "Playback Position": 12.0])
        #expect(panel.debugState()["title"] as? String == "July")
        p = Draw.panel(panel, "music/not-allowed-playing")
        Draw.panel(panel, "music/not-allowed-playing-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "music.play"))
        #expect(source.sent.isEmpty)
        #expect(panel.debugState()["playing"] as? Bool == true, "nothing is shown as done that wasn't")
        #expect(source.requested.count == 1, "who said no is not asked again")
        // Quit: nothing left to allow.
        source.players = []
        source.say(.spotify, ["Player State": "Stopped"])
        #expect(panel.debugState()["refused"] as? Int == 0)
        panel.stop()
    }

    @Test func spotifysCoverComesFromItsOwnPictureHostAndTheChosenPlayerIsShown() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let net = host.fakeNet { $0 == "https://i.scdn.co/image/cover1" ? landscapeJPEG(300, 300, hue: 120, seed: 1) : nil }
        let (panel, source) = made(host)
        source.players = [.music, .spotify]
        source.answers[.music] = .track(MusicTab.playing(playing: false))
        source.answers[.spotify] = .track(MusicTab.playing(.spotify, title: "July", artist: "Ada"))
        panel.opened()
        var state = panel.debugState()
        #expect(state["player"] as? String == "spotify", "the one that plays")
        #expect(net.asked == ["https://i.scdn.co/image/cover1"])
        #expect(state["cover"] as? Bool == true)
        Draw.panel(panel, "music/spotify")
        host.setConfig(table: "music", key: "player", value: "\"music\"")
        panel.configChanged()
        state = panel.debugState()
        #expect(state["player"] as? String == "music", "the one the user chose, though it is paused")
        #expect(state["cover"] as? Bool == true, "with its cover")
        #expect(host.liveChanges == 2, "the closed island has nothing that plays to show")
        Draw.panel(panel, "music/chosen-player")
        // A cover from anywhere else is not fetched.
        var odd = MusicTab.playing(.spotify, title: "August", artist: "Ada")
        odd.artAddress = "https://example.com/cover.jpg"
        source.answers[.spotify] = .track(odd)
        net.forget()
        host.setConfig(table: "music", key: "player", value: "\"auto\"")
        panel.opened()
        #expect(net.asked.isEmpty)
        panel.stop()
    }

    /// Both players open, Spotify with "July" (its notice) and Music with "Paper Boats" (`notice`).
    func both(_ host: FakeHost) -> (MusicPanel, ScriptedMusic, FakeNet) {
        let net = host.fakeNet { $0 == "https://i.scdn.co/image/cover1" ? landscapeJPEG(300, 300, hue: 120, seed: 1) : nil }
        let (panel, source) = made(host)
        source.players = [.music, .spotify]
        return (panel, source, net)
    }

    static func july(_ state: String) -> [String: Any] {
        ["Player State": state, "Name": "July", "Artist": "Ada", "Album": "Low Tide", "Duration": 214_000,
         "Playback Position": 20.0]
    }

    @Test func aSongThatPlaysAlreadyShowsWhenConduStarts() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        host.isOpen = false
        let source = host.fakeMusic()
        source.art = landscapeJPEG(300, 300, hue: 200, seed: 3)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        // No notice comes until the song changes.
        let panel = MusicPanel(host: host)
        panel.start()
        #expect(panel.isLive && host.liveChanges == 1, "the closed island shows it")
        let state = panel.debugState()
        #expect(state["title"] as? String == "Paper Boats" && state["cover"] as? Bool == true)
        panel.stop()
        // Where macOS would have to ask first, nobody is asked.
        source.permissions[.music] = .unasked
        let again = MusicPanel(host: host)
        again.start()
        #expect(!again.isLive && source.asked == [.music] && source.requested.isEmpty && source.surprises == 0)
        again.stop()
    }

    @Test func aCoverNobodySeesIsNotFetched() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[island]\nmusic_line = true\n")
        let (panel, source, net) = both(host)
        host.onConfig = { [weak panel] in panel?.configChanged() }
        source.answers[.spotify] = .track(MusicTab.playing(.spotify, title: "July", artist: "Ada"))
        source.say(.spotify, MusicTab.july("Playing"))
        #expect(net.asked.isEmpty, "the closed island is a thin line")
        panel.opened()
        #expect(net.asked.count == 1 && panel.debugState()["cover"] as? Bool == true, "the tab shows it")
        panel.closed()
        // The next song starts with the tab closed; then the line is given up for the cover.
        var august = MusicTab.playing(.spotify, title: "August", artist: "Ben")
        august.artAddress = "https://i.scdn.co/image/cover2"
        source.answers[.spotify] = .track(august)
        var notice = MusicTab.july("Playing")
        notice["Name"] = "August"
        notice["Artist"] = "Ben"
        source.say(.spotify, notice)
        #expect(net.asked.count == 1)
        host.setConfig(table: "island", key: "music_line", value: "false")
        #expect(net.asked.last == "https://i.scdn.co/image/cover2" && net.asked.count == 2)
        host.setConfig(table: "island", key: "opacity", value: "80")
        #expect(net.asked.count == 2, "another setting asks for nothing")
        panel.stop()
    }

    @Test func theSongsOfOneAlbumShareACoverThatIsFetchedOnce() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source, net) = both(host)
        for title in ["July", "August", "September"] {
            source.answers[.spotify] = .track(MusicTab.playing(.spotify, title: title, artist: "Ada"))
            var notice = MusicTab.july("Playing")
            notice["Name"] = title
            source.say(.spotify, notice)
            let state = panel.debugState()
            #expect(state["title"] as? String == title && state["cover"] as? Bool == true)
        }
        #expect(net.asked == ["https://i.scdn.co/image/cover1"])
        panel.stop()
    }

    @Test func theCoverComesBackWithThePlayerThatGoesOn() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source, net) = both(host)
        func shows(_ title: String) -> Bool {
            let state = panel.debugState()
            return state["title"] as? String == title && state["cover"] as? Bool == true
        }
        func say(_ player: MusicPlayer, _ playing: Bool) {
            TestClock.advance(minutes: 0.1)
            let state = playing ? "Playing" : "Paused"
            if player == .spotify {
                source.answers[player] = .track(MusicTab.playing(.spotify, title: "July", artist: "Ada", playing: playing))
                source.say(player, MusicTab.july(state))
            } else {
                source.answers[player] = .track(MusicTab.playing(playing: playing))
                source.say(player, MusicTab.notice.merging(["Player State": state]) { _, b in b })
            }
        }
        say(.spotify, true)
        #expect(shows("July"))
        say(.music, true)
        say(.spotify, false)
        #expect(shows("Paper Boats"))
        say(.music, false)
        say(.spotify, true)
        #expect(shows("July"), "the same song as before, but another cover was shown meanwhile")
        say(.spotify, false)
        say(.music, true)
        #expect(shows("Paper Boats"))
        // Music is quit: Spotify's song shows, paused, with its cover.
        source.players = [.spotify]
        source.say(.music, ["Player State": "Stopped"])
        #expect(shows("July"))
        #expect(net.asked.count == 1 && source.surprises == 0, "the cover is still known, though Music's was shown meanwhile")
        panel.stop()
    }

    @Test func onlyTheCoverOfTheSongShownIsFetched() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source, net) = both(host)
        source.answers[.spotify] = .track(MusicTab.playing(.spotify, title: "July", artist: "Ada"))
        source.answers[.music] = .track(MusicTab.playing(playing: false))
        source.say(.spotify, MusicTab.july("Playing"))
        for _ in 0..<2 {
            TestClock.advance(minutes: 0.1)
            panel.opened()
            #expect(panel.debugState()["player"] as? String == "spotify" && panel.debugState()["cover"] as? Bool == true)
            panel.closed()
        }
        #expect(net.asked.count == 1, "opening the tab fetches nothing again")
        panel.stop()
    }

    @Test func openingTheTabDoesNotChangeWhichPlayerShows() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source, net) = both(host)
        source.answers[.spotify] = .track(MusicTab.playing(.spotify, title: "July", artist: "Ada", playing: false))
        source.answers[.music] = .track(MusicTab.playing(playing: false))
        // Nobody has said anything yet: one of them, and the same one every time.
        for _ in 0..<3 {
            TestClock.advance(minutes: 0.1)
            panel.opened()
            #expect(panel.debugState()["player"] as? String == "music")
            panel.closed()
        }
        #expect(net.asked.isEmpty)
        // Spotify is heard from: it stays, though Music is asked after it.
        source.say(.spotify, MusicTab.july("Paused"))
        TestClock.advance(minutes: 0.1)
        panel.opened()
        #expect(panel.debugState()["player"] as? String == "spotify")
        panel.stop()
    }

    @Test func aLargeCoverIsKeptSmall() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source, _) = both(host)
        host.fakeNet { _ in landscapeJPEG(1200, 900, hue: 120, seed: 1) }
        source.art = landscapeJPEG(1000, 1000, hue: 200, seed: 3)
        for t in [MusicTab.playing(), MusicTab.playing(.spotify, title: "July", artist: "Ada")] {
            TestClock.advance(minutes: 0.1)
            source.players = [t.player]
            source.answers[t.player] = .track(t)
            panel.opened()
            let side = panel.cover?.image.map { max($0.size.width, $0.size.height) }
            #expect(side == 524, "\(t.player): two pixels for each of the 262 points it fills")
        }
        panel.stop()
    }

    @Test func theClosedIslandShowsWhatPlays() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, source) = made(host)
        source.players = [.music]
        source.answers[.music] = .track(MusicTab.playing())
        panel.opened()
        panel.closed()
        let notch = ScreenInfo(id: "n", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 32, scale: 2)
        let plain = ScreenInfo(id: "p", width: 1920, height: 1080, notchX: 0, notchWidth: 0, notchHeight: 0, menuBarHeight: 24, scale: 2)
        for (name, screen, size) in [("notch", notch, SizeClass.collapsed), ("plain", plain, .collapsed), ("notch-title", notch, .music), ("plain-title", plain, .music)] {
            host.setConfig(table: "island", key: "music_title", value: size == .music ? "true" : "false")
            let layout = Placement.layout(screen, host.config.island, size)
            let image = Draw.closed("music/closed-\(name)", layout, on: screen, theme: host.theme) { p in
                #expect(panel.drawClosed(p, layout))
            }
            #expect(image.map(Draw.colours) ?? 0 > 3)
        }
        // The title and who sings it are there when the island made room for them, and only then.
        func closed(_ title: String, _ artist: String, _ screen: ScreenInfo, _ size: SizeClass) -> Data? {
            host.setConfig(table: "island", key: "music_title", value: size == .music ? "true" : "false")
            source.answers[.music] = .track(MusicTab.playing(title: title, artist: artist))
            panel.opened()
            panel.closed()
            let l = Placement.layout(screen, host.config.island, size)
            return Painter.picture(width: l.rect.w, height: l.rect.h, theme: host.theme) { p in #expect(panel.drawClosed(p, l)) }.image?.dataProvider?.data as Data?
        }
        for screen in [notch, plain] {
            let one = closed("Paper Boats", "The Lanterns", screen, .music)
            #expect(one != nil && one != closed("Low Tide", "The Lanterns", screen, .music), "the title on \(screen.id)")
            #expect(one != closed("Paper Boats", "Ada", screen, .music), "the artist on \(screen.id)")
        }
        for screen in [notch, plain] {
            #expect(closed("Paper Boats", "The Lanterns", screen, .collapsed) == closed("Low Tide", "Ada", screen, .collapsed), "not asked for, not shown")
            let long = Placement.layout(screen, host.config.island, .music)
            _ = closed("A Song With a Title That Goes On and On", "An Orchestra With a Long Name as Well", screen, .music)
            Draw.picture("music/closed-\(screen.id)-long", w: long.rect.w, h: long.rect.h, theme: host.theme) { p in
                p.fill(Rect(x: 0, y: 0, w: long.rect.w, h: long.rect.h), host.theme.tint.alpha(1), radius: long.radius)
                #expect(panel.drawClosed(p, long))
            }
        }
        // Paused, the closed island goes back to the clock.
        panel.act(Action("music.play"))
        let layout = Placement.layout(notch, host.config.island, .music)
        _ = Painter.picture(width: layout.rect.w, height: layout.rect.h, theme: host.theme) { p in #expect(!panel.drawClosed(p, layout)) }
        panel.stop()
    }
}

/// The bars beside a song that plays, on layers that move by themselves.
@Suite struct TheMovingBars {
    let wanted = RhythmRequest(rect: Rect(x: 30, y: 9, w: 14, h: 14), color: RGBA(0, 200, 180))

    @Test func onAStillIslandTheBarsAreLeftToTheLayers() {
        let host = FakeHost()
        var left: RhythmRequest?
        let empty = Painter.picture(width: 60, height: 32, theme: host.theme) { _ in }
        let picture = Painter.picture(width: 60, height: 32, theme: host.theme) { p in
            p.barsMoveAlone = true
            p.rhythm(in: Rect(x: 7, y: 0, w: 60, h: 32))
            left = p.rhythm
        }
        #expect(left?.rect == wanted.rect, "said where they go")
        #expect(picture.image.map(Draw.colours) == empty.image.map(Draw.colours), "and not drawn as well")
        let drawn = Painter.picture(width: 60, height: 32, theme: host.theme) { p in
            p.rhythm(in: Rect(x: 0, y: 0, w: 60, h: 32))
            #expect(p.rhythm == nil)
        }
        #expect(drawn.image.map(Draw.colours) ?? 0 > 1, "in a picture, and while the island moves, they are drawn")
    }

    @Test func theLayersStandWhereTheBarsWereDrawnAndGoOnByThemselves() throws {
        let bars = RhythmBars()
        #expect(!bars.moving && bars.layer.isHidden)
        bars.show(wanted, origin: CGPoint(x: 10, y: 4), height: 50)
        #expect(bars.moving && !bars.layer.isHidden)
        for (i, bar) in try #require(bars.layer.sublayers).enumerated() {
            let drawn = wanted.bar(i, height: 1)
            // Layers count from the bottom: 50 - 4 - what is under it in the island.
            #expect(bar.frame == CGRect(x: 10 + drawn.x, y: 50 - 4 - drawn.maxY, width: 3, height: 14))
            let a = try #require(bar.animation(forKey: "rhythm") as? CAKeyframeAnimation)
            #expect(a.repeatCount == .infinity && !a.isRemovedOnCompletion, "it doesn't end while the song goes on")
            let heights = try #require(a.values as? [Double])
            #expect(a.calculationMode == .discrete && a.keyTimes?.count == heights.count + 1 && heights.count == 54, "fifteen steps a second")
            #expect(heights.max()! - heights.min()! > 9 && heights.min()! >= 3.5 && heights.max()! <= 14)
            let jumps = zip(heights, heights.dropFirst() + [heights[0]]).map { abs($0 - $1) }
            #expect(jumps.max()! < 3, "each step is small, so the steps don't show")
        }
    }

    @Test func aRedrawDoesNotStartThemAgainAndTheEndOfTheSongStopsThem() throws {
        let bars = RhythmBars()
        bars.show(wanted, origin: .zero, height: 32)
        let first = try #require(bars.layer.sublayers?.first)
        let began = first.animation(forKey: "rhythm")?.timeOffset
        usleep(20_000)
        var other = wanted
        other.color = RGBA(200, 0, 0)
        bars.show(other, origin: .zero, height: 32)
        #expect(first.animation(forKey: "rhythm")?.timeOffset == began, "another colour, the same movement")
        #expect(first.backgroundColor == other.color.cg)
        bars.show(nil, origin: .zero, height: 32)
        #expect(!bars.moving && bars.layer.isHidden && bars.heights.isEmpty)
        #expect(first.animation(forKey: "rhythm") == nil, "nothing is left running")
        bars.show(wanted, origin: .zero, height: 32)
        #expect(bars.moving)
    }
}

/// Listening to the real Core Audio. What changes is a device that only this
/// test's process sees (a private one, made and removed here): the Mac's own
/// devices, levels and switches are left alone.
@Suite struct ListeningToTheSound {
    // (The test runs beside the main thread, which is where Core Audio's news is told.)
    private func main<T>(_ body: () -> T) -> T { DispatchQueue.main.sync(execute: body) }
    private func wait() { usleep(250_000) }

    /// A device comes and goes.
    private func change() throws {
        var id = AudioObjectID(0)
        let about: [String: Any] = [kAudioAggregateDeviceUIDKey: "condu-test-\(UUID().uuidString)", kAudioAggregateDeviceNameKey: "Condu test",
                                    kAudioAggregateDeviceIsPrivateKey: true]
        try #require(AudioHardwareCreateAggregateDevice(about as CFDictionary, &id) == noErr)
        wait()
        AudioHardwareDestroyAggregateDevice(id)
        wait()
    }

    @Test func listeningAgainAfterAnotherDeviceDoesNotPileUp() throws {
        try #require(!Thread.isMainThread)
        let audio = main { MacAudio() }
        var told = 0
        let token = main { audio.watch { _ in told += 1 } }
        wait()
        try change()
        let once = main { audio.heard }
        try #require(once > 0, "Core Audio told of the device")
        // As after ten changes of the device in use: before, every one left its listeners behind.
        main { for _ in 0..<10 { audio.listenAgain() } }
        wait()
        let before = main { () -> Int in
            told = 0
            return audio.heard
        }
        try change()
        let calls = main { audio.heard } - before, tells = main { told }
        #expect(calls <= 2 * once, "called \(calls) times, \(once) at first")
        #expect(tells > 0 && tells <= calls, "what comes in together is told once")
        // Nobody listens any more: nothing is called.
        main { audio.unwatch(token) }
        wait()
        let after = main { audio.heard }
        try change()
        #expect(main { audio.heard } == after)
    }
}

@Suite struct ControlsTab {
    func made(_ host: FakeHost) -> (ControlsPanel, ScriptedControls) {
        let mac = host.services.scriptControls()
        mac.level = 0.4375
        mac.devices_ = [AudioDevice(id: 1, name: "MacBook Air Speakers", isDefault: true), AudioDevice(id: 2, name: "Headphones", isDefault: false),
                        AudioDevice(id: 3, name: "Studio Display Speakers in the Living Room", isDefault: false)]
        mac.wifiName = "Harbour Guest"
        mac.found = [WifiNetwork(name: "Harbour Guest", signal: -48, secured: true), WifiNetwork(name: "Cafe by the Water, upstairs", signal: -66, secured: false),
                     WifiNetwork(name: "Library", signal: -81, secured: true), WifiNetwork(name: "Cafe by the Water, upstairs", signal: -80, secured: false),
                     WifiNetwork(name: "Harbour Office", signal: -72, secured: true), WifiNetwork(name: "Pier 4", signal: -85, secured: true)]
        mac.paired = [BluetoothDevice(id: "aa-01", name: "Headphones", connected: true), BluetoothDevice(id: "aa-02", name: "Keyboard", connected: false),
                      BluetoothDevice(id: "aa-03", name: "A Speaker With A Long Name In The Kitchen", connected: false)]
        mac.power = Battery(percent: 64, charging: false, pluggedIn: false)
        return (ControlsPanel(host: host), mac)
    }

    @Test func theTilesAndTheSoundAreReadWhileTheTabIsOpenAndOnlyThen() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, mac) = made(host)
        #expect((panel.debugState()["watching"] as? [String])?.isEmpty == true)
        panel.opened()
        var state = panel.debugState()
        #expect(state["watching"] as? [String] == ["audio", "wifi", "power"])
        #expect(state["volume"] as? Int == 44 && state["outputs"] as? Int == 3 && state["battery"] as? Int == 64)
        #expect(state["on"] as? [String] == ["wifi", "mic"])
        #expect(!mac.did.contains("devices"), "Bluetooth is not asked before its list was ever opened")
        var p = Draw.panel(panel, "controls/tiles")
        Draw.panel(panel, "controls/tiles-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "controls/tiles-light", theme: light)
        inTurkish {
            Draw.panel(panel, "tr/controls")
            Draw.panel(panel, "tr/controls-narrow", w: Draw.narrow.w)
        }
        // The volume follows the line while it is dragged; the speaker mutes.
        if let r = p?.hits.region(for: Action("ctl.volume"))?.rect {
            panel.press(Press(action: Action("ctl.volume"), phase: .down, x: r.x + r.w * 0.75, y: r.midY, rect: r))
            panel.press(Press(action: Action("ctl.volume"), phase: .up, x: r.x + r.w * 0.75, y: r.midY, rect: r))
            #expect(mac.level == 0.75)
        } else {
            Issue.record("no volume line")
        }
        #expect(Draw.click(panel, p, "ctl.mute"))
        #expect(mac.isMuted)
        Draw.panel(panel, "controls/muted")
        // Dragging the line again takes the mute away.
        if let r = p?.hits.region(for: Action("ctl.volume"))?.rect {
            panel.press(Press(action: Action("ctl.volume"), phase: .up, x: r.x + r.w * 0.5, y: r.midY, rect: r))
            #expect(!mac.isMuted && mac.level == 0.5)
        }
        // Another output; the microphone; dark mode.
        #expect(Draw.click(panel, p, "ctl.output:2"))
        #expect(mac.devices_.first { $0.isDefault }?.name == "Headphones")
        #expect(Draw.click(panel, p, "ctl.tile:mic"))
        #expect(mac.mic == true)
        #expect(Draw.click(panel, p, "ctl.tile:dark"))
        #expect(mac.isDark)
        state = panel.debugState()
        #expect(state["on"] as? [String] == ["wifi", "dark"])
        p = Draw.panel(panel, "controls/changed")
        // The Mac changes elsewhere (a key, the menu bar): the tab follows.
        mac.level = 0.1
        mac.say(.volume)
        #expect(panel.debugState()["volume"] as? Int == 10)
        // macOS says no to dark mode: said, and nothing shown as done.
        mac.refusesDark = true
        panel.act(Action("ctl.tile", "dark"))
        #expect(mac.isDark && panel.debugState()["note"] as? Bool == true)
        Draw.panel(panel, "controls/dark-refused")
        Draw.panel(panel, "controls/dark-refused-narrow", w: Draw.narrow.w)
        // What macOS has no public switch for opens its page of System Settings.
        for (tile, page) in [("nightShift", "com.apple.preference.displays"), ("focus", "com.apple.preference.notifications?focus"), ("battery", "com.apple.preference.battery")] {
            panel.act(Action("ctl.tile", tile))
            #expect(host.opened.last?.absoluteString == "x-apple.systempreferences:\(page)", "\(tile)")
        }
        #expect(host.collapses == 3)
        panel.closed()
        #expect((panel.debugState()["watching"] as? [String])?.isEmpty == true, "closed, nothing listens")
        mac.say(.volume)
    }

    /// A scripted Mac that counts what is read of it.
    final class Counted: AudioSource, WifiSource, PowerSource {
        let mac: ScriptedControls
        var reads: [String: Int] = [:]
        init(_ mac: ScriptedControls) { self.mac = mac }
        private func count<T>(_ what: String, _ answer: T) -> T {
            reads[what, default: 0] += 1
            return answer
        }
        var volume: Double? { count("volume", mac.volume) }
        var muted: Bool { count("muted", mac.muted) }
        func setVolume(_ level: Double) { mac.setVolume(level) }
        func setMuted(_ muted: Bool) { mac.setMuted(muted) }
        func outputs() -> [AudioDevice] { count("outputs", mac.outputs()) }
        func setOutput(_ id: UInt32) { mac.setOutput(id) }
        var micMuted: Bool? { count("mic", mac.micMuted) }
        func setMicMuted(_ muted: Bool) { mac.setMicMuted(muted) }
        func watch(_ changed: @escaping (AudioChange) -> Void) -> Int { mac.watch(changed) }
        var on: Bool? { count("wifi", mac.on) }
        var name: String? { count("wifi", mac.name) }
        var joined: Bool { count("wifi", mac.joined) }
        func setPower(_ on: Bool) -> Bool { mac.setPower(on) }
        func networks() -> [WifiNetwork] { mac.networks() }
        var namesPermission: Permission { count("names", mac.namesPermission) }
        func askForNames() { mac.askForNames() }
        func watch(_ changed: @escaping (()) -> Void) -> Int { mac.watch(changed) }
        func battery() -> Battery? { count("battery", mac.battery()) }
        func unwatch(_ token: Int) { mac.unwatch(token) }
    }

    @Test func draggingTheVolumeReadsOnlyTheVolumeAndDrawingReadsNothing() {
        let host = FakeHost()
        let (panel, mac) = made(host)
        let counted = Counted(mac)
        host.services.slots["audio"] = counted as AudioSource
        host.services.slots["wifi"] = counted as WifiSource
        host.services.slots["power"] = counted as PowerSource
        panel.opened()
        counted.reads = [:]
        let r = Rect(x: 0, y: 0, w: 100, h: 20)
        for i in 1...10 {
            panel.press(Press(action: Action("ctl.volume"), phase: i == 1 ? .down : i == 10 ? .up : .drag, x: Double(i) * 8, y: 10, rect: r))
        }
        #expect(mac.level == 0.8 && panel.debugState()["volume"] as? Int == 80)
        #expect(Set(counted.reads.keys) == ["volume", "muted"])
        panel.act(Action("ctl.tile", "wifi"))
        counted.reads = [:]
        Draw.panel(panel, "controls/wifi")
        #expect(counted.reads.isEmpty)
        panel.closed()
    }

    @Test func wifiIsAskedForInTheBackgroundAndWhatWasKnownStandsMeanwhile() {
        let host = FakeHost()
        let (panel, mac) = made(host)
        mac.wifiOn = true
        panel.opened()
        #expect(panel.debugState()["wifi"] as? Bool == true)
        panel.closed()
        var waiting: [() -> Void] = []
        host.services.work.run = { waiting.append($0) }
        mac.wifiOn = false
        panel.opened()
        #expect(panel.debugState()["wifi"] as? Bool == true && waiting.count == 1, "opened without waiting for macOS")
        mac.sayWifi()
        #expect(waiting.count == 2)
        // The answers come in the other order: only that of the last look counts.
        waiting[1]()
        #expect(panel.debugState()["wifi"] as? Bool == false)
        mac.wifiOn = true
        waiting[0]()
        #expect(panel.debugState()["wifi"] as? Bool == false)
        panel.closed()
    }

    /// Asking macOS whether Bluetooth may be used took 35 ms, twice at every opening and once at every draw of the list.
    @Test func whetherBluetoothMayBeUsedIsAskedInTheBackgroundAndNotAtEveryDraw() {
        final class Counting: BluetoothSource {
            let inner: BluetoothSource
            var asked = 0
            init(_ inner: BluetoothSource) { self.inner = inner }
            var permission: Permission { asked += 1; return inner.permission }
            var on: Bool? { inner.on }
            func devices() -> [BluetoothDevice] { inner.devices() }
            func connect(_ id: String) -> Bool { inner.connect(id) }
            func disconnect(_ id: String) -> Bool { inner.disconnect(id) }
            func watch(_ changed: @escaping (()) -> Void) -> Int { inner.watch(changed) }
            func unwatch(_ token: Int) { inner.unwatch(token) }
        }
        let host = FakeHost()
        let (panel, mac) = made(host)
        let counted = Counting(host.services.bluetooth)
        host.services.slots["bluetooth"] = counted as BluetoothSource
        host.keep("controls.json", ["bluetooth": true])
        var waiting: [() -> Void] = []
        host.services.work.run = { waiting.append($0) }
        panel.opened()
        #expect(counted.asked == 0 && !mac.bluetoothWatched, "the island doesn't wait for it")
        waiting.removeFirst()()
        #expect(counted.asked == 1 && mac.bluetoothWatched && mac.did.contains("devices"))
        panel.act(Action("ctl.tile", "bluetooth"))
        let before = counted.asked
        for _ in 0..<5 { Draw.panel(panel, "controls/bluetooth") }
        #expect(counted.asked == before)
        // Closed before the answer comes: nobody is left listening.
        panel.closed()
        waiting = []
        panel.opened()
        panel.closed()
        waiting.removeFirst()()
        #expect(!mac.bluetoothWatched)
    }

    @Test func theIslandGoesOnWhileMacOSAsksWhetherDarkModeMayBeSwitched() throws {
        let host = FakeHost()
        let (panel, mac) = made(host)
        mac.darkPermission = .unasked
        var waiting: [() -> Void] = []
        host.services.work.run = { waiting.append($0) }
        /// What macOS says of Wi-Fi is read in the background too, each time the Mac is looked at.
        func settle() { while !waiting.isEmpty { waiting.removeFirst()() } }
        panel.opened()
        settle()
        panel.act(Action("ctl.tile", "dark"))
        #expect(mac.did.isEmpty && waiting.count == 1, "asked in the background, the script not run yet")
        #expect(panel.debugState()["dark"] as? Bool == false && panel.debugState()["note"] as? Bool == false)
        // Pressed again while the question stands: once is enough.
        panel.act(Action("ctl.tile", "dark"))
        #expect(waiting.count == 1)
        // The answer is yes.
        mac.darkReply = .allowed
        settle()
        #expect(mac.did == ["ask for system events", "dark true"])
        #expect(mac.isDark && panel.debugState()["dark"] as? Bool == true && panel.debugState()["note"] as? Bool == false)
        // From then on without asking, but still not on the main thread: macOS takes a moment to switch.
        panel.act(Action("ctl.tile", "dark"))
        #expect(mac.isDark && waiting.count == 1)
        settle()
        #expect(mac.did == ["ask for system events", "dark true", "dark false"] && !mac.isDark)
        // The answer is no: no script that would bring up the question once more, and the tab says how to allow it.
        mac.darkPermission = .unknown
        panel.act(Action("ctl.tile", "dark"))
        mac.darkReply = .refused
        waiting.removeFirst()()
        #expect(mac.did.last == "ask for system events" && !mac.isDark)
        #expect(panel.debugState()["dark"] as? Bool == false && panel.debugState()["note"] as? Bool == true)
        panel.closed()
    }

    @Test func aMacWithoutSomeOfItStillDraws() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let mac = host.services.scriptControls()
        mac.level = nil
        mac.devices_ = []
        mac.mic = nil
        mac.wifiOn = nil
        mac.power = nil
        let panel = ControlsPanel(host: host)
        panel.opened()
        #expect((panel.debugState()["on"] as? [String])?.isEmpty == true)
        Draw.panel(panel, "controls/bare")
        Draw.panel(panel, "controls/bare-narrow", w: Draw.narrow.w)
        panel.act(Action("ctl.tile", "mic"))
        #expect(host.opened.last?.absoluteString == "x-apple.systempreferences:com.apple.preference.sound")
        panel.act(Action("ctl.tile", "wifi"))
        Draw.panel(panel, "controls/no-wifi")
        panel.closed()
    }

    @Test func theWifiListShowsTheNetworksInRangeAndSwitchesWifi() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, mac) = made(host)
        panel.opened()
        var p = Draw.panel(panel, "controls/before-wifi")
        #expect(Draw.click(panel, p, "ctl.tile:wifi"))
        var state = panel.debugState()
        #expect(state["detail"] as? String == "wifi" && state["networks"] as? Int == 5, "each name once")
        #expect(mac.did.contains("scan"))
        p = Draw.panel(panel, "controls/wifi")
        Draw.panel(panel, "controls/wifi-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "controls/wifi-light", theme: light)
        inTurkish { Draw.panel(panel, "tr/controls-wifi-narrow", w: Draw.narrow.w) }
        panel.scrolled(dy: -200, x: 0, y: 0)
        Draw.panel(panel, "controls/wifi-scrolled")
        #expect(Draw.click(panel, p, "ctl.wifiPower"))
        #expect(mac.wifiOn == false)
        state = panel.debugState()
        #expect(state["wifi"] as? Bool == false && state["networks"] as? Int == 0)
        p = Draw.panel(panel, "controls/wifi-off")
        // macOS doesn't let it be switched back on: said.
        mac.refusesPower = true
        #expect(Draw.click(panel, p, "ctl.wifiPower"))
        #expect(mac.wifiOn == false && panel.debugState()["note"] as? Bool == true)
        Draw.panel(panel, "controls/wifi-refused")
        mac.refusesPower = false
        panel.act(Action("ctl.wifiPower"))
        #expect(panel.debugState()["networks"] as? Int == 5)
        // Without the Location permission macOS gives no names: the tab says so and asks only when told to.
        mac.names = false
        panel.act(Action("ctl.back"))
        panel.act(Action("ctl.tile", "wifi"))
        #expect(!mac.did.contains("ask for names"))
        p = Draw.panel(panel, "controls/wifi-no-names")
        Draw.panel(panel, "controls/wifi-no-names-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/controls-wifi-names-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, p, "ctl.names"))
        #expect(mac.did.last == "ask for names")
        // The answer is yes: the list fills at once.
        mac.names = true
        mac.sayWifi()
        #expect(panel.debugState()["networks"] as? Int == 5)
        // Right after the start macOS hasn't said yet: that is no reason to ask again for what was given.
        mac.names = false
        mac.namesUnknown = true
        mac.sayWifi()
        p = Draw.panel(panel, "controls/wifi-names-unknown")
        #expect(!Draw.click(panel, p, "ctl.names"))
        mac.namesUnknown = false
        // It was no: macOS doesn't ask a second time, so the button opens the page where it can be changed.
        mac.names = false
        mac.namesRefused = true
        panel.act(Action("ctl.back"))
        panel.act(Action("ctl.tile", "wifi"))
        p = Draw.panel(panel, "controls/wifi-names-refused")
        Draw.panel(panel, "controls/wifi-names-refused-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/controls-wifi-names-refused-narrow", w: Draw.narrow.w) }
        let asked = mac.did.filter { $0 == "ask for names" }.count
        #expect(Draw.click(panel, p, "ctl.names"))
        #expect(host.opened.last?.absoluteString == "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
        #expect(mac.did.filter { $0 == "ask for names" }.count == asked)
        #expect(Draw.click(panel, p, "ctl.more"))
        #expect(host.opened.last?.absoluteString == "x-apple.systempreferences:com.apple.wifi-settings-extension")
        #expect(panel.key(.escape))
        #expect(panel.debugState()["detail"] as? String == "")
        panel.closed()
    }

    @Test func whatComesBackAfterTheTabWasClosedIsNotKeptButAFailureIsSaid() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, mac) = made(host)
        var waiting: [() -> Void] = []
        host.services.work.run = { waiting.append($0) }
        /// What macOS says of Wi-Fi is read in the background too, each time the Mac is looked at.
        func settle() { while !waiting.isEmpty { waiting.removeFirst()() } }
        panel.opened()
        settle()
        panel.act(Action("ctl.tile", "wifi"))
        #expect(waiting.count == 1 && panel.debugState()["networks"] as? Int == 0)
        // The island closes while the networks are looked for.
        panel.closed()
        waiting.removeFirst()()
        #expect(panel.debugState()["networks"] as? Int == 0, "the old list would show first the next time")
        panel.opened()
        settle()
        panel.act(Action("ctl.tile", "wifi"))
        #expect(waiting.count == 1, "and they are looked for again")
        waiting.removeFirst()()
        #expect(panel.debugState()["networks"] as? Int == 5)
        panel.act(Action("ctl.back"))
        // It closes while a device is being connected, which then doesn't: a popup says so. One that does needs no word.
        panel.act(Action("ctl.tile", "bluetooth"))
        mac.refusesConnect = true
        panel.act(Action("ctl.bt", "aa-02"))
        panel.closed()
        settle()
        #expect(host.popups.map(\.title) == ["Keyboard didn't connect. Is it switched on and near?"])
        #expect(panel.debugState()["note"] as? Bool == false)
        mac.refusesConnect = false
        panel.opened()
        settle()
        panel.act(Action("ctl.tile", "bluetooth"))
        panel.act(Action("ctl.bt", "aa-02"))
        panel.closed()
        settle()
        #expect(mac.paired[1].connected && host.popups.count == 1)
    }

    @Test func bluetoothIsAskedOnlyOnceItsListWasOpenedAndDevicesConnectFromThere() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, mac) = made(host)
        panel.opened()
        #expect(!mac.bluetoothWatched && !mac.did.contains("devices"))
        var used = 0
        let o = NotificationCenter.default.addObserver(forName: ControlsPanel.usedBluetooth, object: nil, queue: nil) { _ in used += 1 }
        defer { NotificationCenter.default.removeObserver(o) }
        panel.act(Action("ctl.tile", "bluetooth"))
        #expect(used == 1)
        #expect(host.kept("controls.json", ["bluetooth": false]) == ["bluetooth": true])
        var state = panel.debugState()
        #expect(state["detail"] as? String == "bluetooth" && state["devices"] as? Int == 3 && state["bluetoothUsed"] as? Bool == true)
        #expect(mac.bluetoothWatched)
        var p = Draw.panel(panel, "controls/bluetooth")
        Draw.panel(panel, "controls/bluetooth-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/controls-bluetooth-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, p, "ctl.bt:aa-02"))
        #expect(mac.did.contains("connect aa-02") && mac.paired[1].connected)
        #expect(Draw.click(panel, p, "ctl.bt:aa-01"))
        #expect(mac.did.contains("disconnect aa-01") && !mac.paired[0].connected)
        p = Draw.panel(panel, "controls/bluetooth-changed")
        // macOS says "done" at once and the device follows later: until then the row says that it is being worked on.
        mac.bluetoothLag = 4
        var busy: [Int] = []
        host.services.work.pause = { _ in
            busy.append(panel.debugState()["busy"] as? Int ?? 0)
            if busy.count == 1 { Draw.panel(panel, "controls/bluetooth-disconnecting") }
        }
        #expect(Draw.click(panel, p, "ctl.bt:aa-02"))
        #expect(busy.count >= 2 && busy.allSatisfy { $0 == 1 }, "\(busy)")
        #expect(!mac.paired[1].connected && panel.debugState()["busy"] as? Int == 0 && panel.debugState()["note"] as? Bool == false)
        // One that never does: said, after ten seconds at most.
        mac.bluetoothLag = 1000
        busy = []
        panel.act(Action("ctl.bt", "aa-02"))
        #expect(busy.count == ControlsLogic.linkLooks && panel.debugState()["busy"] as? Int == 0)
        #expect(panel.debugState()["note"] as? Bool == true)
        mac.bluetoothLag = 0
        // A device that doesn't answer: said, and nothing shown as done.
        mac.refusesConnect = true
        panel.act(Action("ctl.bt", "aa-03"))
        #expect(!mac.paired[2].connected && panel.debugState()["note"] as? Bool == true)
        Draw.panel(panel, "controls/bluetooth-failed")
        Draw.panel(panel, "controls/bluetooth-failed-narrow", w: Draw.narrow.w)
        panel.act(Action("ctl.more"))
        #expect(host.opened.last?.absoluteString == "x-apple.systempreferences:com.apple.preferences.Bluetooth")
        // Back on the tiles, the connected device's name is on the tile.
        panel.opened()
        state = panel.debugState()
        #expect((state["watching"] as? [String])?.contains("bluetooth") == true)
        Draw.panel(panel, "controls/tiles-with-bluetooth")
        mac.bluetoothOn = false
        panel.act(Action("ctl.tile", "bluetooth"))
        #expect(used == 1, "said once")
        Draw.panel(panel, "controls/bluetooth-off")
        panel.closed()
        #expect(!mac.bluetoothWatched)
    }

    @Test func aBluetoothPermissionMacOSHasForgottenIsAskedForOnlyFromTheList() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, mac) = made(host)
        // The list was used before; then Condu was rebuilt.
        host.keep("controls.json", ["bluetooth": true])
        mac.bluetoothPermission = .unasked
        let popups = SystemPopups(services: host.services, gate: host.gate) { host.show($0) }
        popups.follow(Config.parse("").0.popups)
        panel.opened()
        mac.sayWifi()
        #expect(mac.bluetoothQuestions == 0 && !mac.bluetoothWatched && !popups.listening.contains("bluetooth"))
        Draw.panel(panel, "controls/tiles-bluetooth-unasked")
        // Its list is opened: macOS asks, and the list waits for the answer.
        panel.act(Action("ctl.tile", "bluetooth"))
        #expect(mac.bluetoothQuestions > 0)
        Draw.panel(panel, "controls/bluetooth-asking")
        Draw.panel(panel, "controls/bluetooth-asking-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/controls-bluetooth-asking-narrow", w: Draw.narrow.w) }
        panel.lookAtBluetooth()
        #expect(panel.debugState()["devices"] as? Int == 0)
        mac.bluetoothPermission = .allowed
        panel.lookAtBluetooth()
        #expect(panel.debugState()["devices"] as? Int == 3)
        #expect(popups.listening.contains("bluetooth"), "and devices say when they come and go again")
        // Taken back in System Settings.
        mac.bluetoothPermission = .refused
        panel.opened()
        panel.act(Action("ctl.tile", "bluetooth"))
        let p = Draw.panel(panel, "controls/bluetooth-refused")
        Draw.panel(panel, "controls/bluetooth-refused-narrow", w: Draw.narrow.w)
        inTurkish { Draw.panel(panel, "tr/controls-bluetooth-refused-narrow", w: Draw.narrow.w) }
        #expect(Draw.click(panel, p, "ctl.allowBluetooth"))
        #expect(host.opened.last?.absoluteString == "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")
        panel.closed()
        popups.stop()
    }

    /// The real calls, which must not bring up a question. (They did not when
    /// tried; if they did, the test would wait for someone to answer.)
    @Test func whereThePermissionsStandIsFoundOutWithoutAsking() {
        let began = Date()
        let music = MacMusic()
        for player in MusicPlayer.allCases {
            let p = music.permission(player)
            #expect(music.running(player) || p == .unknown)
        }
        _ = MacBluetooth().permission
        #expect(Date().timeIntervalSince(began) < 1.5)
    }

    /// Quick Controls listens while it is open. macOS keeps a port for every listener that was ever made.
    @Test func listeningToTheBatteryAgainAndAgainLeavesNothingBehind() {
        func ports() -> Int {
            var names: mach_port_name_array_t?, types: mach_port_type_array_t?, n: mach_msg_type_number_t = 0, t: mach_msg_type_number_t = 0
            guard mach_port_names(mach_task_self_, &names, &n, &types, &t) == KERN_SUCCESS else { return -1 }
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: names), vm_size_t(n) * 4)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: types), vm_size_t(t) * 4)
            return Int(n)
        }
        let power = MacPower()
        power.unwatch(power.watch { _ in })
        let before = ports()
        for _ in 0..<50 { power.unwatch(power.watch { _ in }) }
        #expect(ports() - before < 10, "\(before) at first, now \(ports())")
    }

    @Test func theRealSwitchesCanBeReadWithoutTouchingThem() {
        // Read only, and only that the calls answer: nothing is set, no permission is asked for, Bluetooth is left alone.
        let audio = MacAudio()
        if let v = audio.volume { #expect(v >= 0 && v <= 1) }
        _ = audio.muted
        _ = audio.micMuted
        let outputs = audio.outputs()
        #expect(outputs.filter { $0.isDefault }.count <= 1)
        #expect(outputs.allSatisfy { !$0.name.isEmpty })
        let token = audio.watch { _ in }
        audio.unwatch(token)
        if let b = MacPower().battery() { #expect((0...100).contains(b.percent)) }
        // Wi-Fi: whether a network is joined, which macOS tells without Location; Bluetooth: what can be seen without its permission.
        let wifi = MacWifi()
        if wifi.on != true { #expect(!wifi.joined) }
        if wifi.name != nil { #expect(wifi.joined) }
        let wireless = MacWireless()
        #expect(wireless.connected() == wireless.connected() && !wireless.connected().contains(""))
        for _ in 0..<3 { wireless.unwatch(wireless.watch { _ in }) }
        #expect(MacWireless.mark("AA:0B:1C") == MacWireless.mark("aa-0b-1c"), "one device, whichever list it is in")
        _ = MacAppearance().dark
        let keys = MacKeys()
        if !keys.trusted { #expect(!keys.start(taking: true, capsLock: true, { _ in false }, lost: {}), "without the permission no key is listened to") }
        keys.stop()
    }
}

@Suite struct SystemPopupsTests {
    func made(_ host: FakeHost, _ config: String = "") -> (SystemPopups, ScriptedControls) {
        let mac = host.services.scriptControls()
        mac.power = Battery(percent: 64, charging: false, pluggedIn: false)
        mac.wifiName = "Harbour Guest"
        mac.paired = [BluetoothDevice(id: "aa-01", name: "Headphones", connected: false)]
        let popups = SystemPopups(services: host.services, gate: host.gate) { host.show($0) }
        popups.follow(Config.parse(config).0.popups)
        return (popups, mac)
    }

    @Test func theVolumeShowsWhenItChangesAndOnlyThen() {
        let host = FakeHost()
        let (popups, mac) = made(host)
        #expect(popups.listening == ["audio", "power", "wireless"], "by default: nothing that needs a permission")
        mac.say(.volume)
        #expect(host.popups.isEmpty, "told, but nothing changed")
        mac.setVolume(0.6)
        #expect(host.popups.last?.kind == .level(0.6) && host.popups.last?.body == "60%")
        mac.setMuted(true)
        #expect(host.popups.last?.kind == .level(0) && host.popups.last?.body == "Muted")
        #expect(host.popups.map(\.key) == ["volume", "volume"], "each replaces the one before")
        // Another output with another level is no change the user made.
        mac.level = 0.2
        mac.say(.device)
        #expect(host.popups.count == 2)
        mac.setMicMuted(true)
        #expect(host.popups.last?.title == "Muted" && host.popups.last?.body == "Microphone")
        popups.stop()
        #expect(popups.listening.isEmpty)
        mac.setVolume(0.9)
        #expect(host.popups.count == 3)
    }

    /// As macOS' log had it for real headphones: the new output at 62.5%, and 0.25 s later 62.2%, in the headphones' own steps.
    @Test func headphonesThatSayTheirOwnLevelOnceConnectedDoNotCoverTheirName() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (popups, mac) = made(host)
        defer { popups.stop() }
        mac.level = 0.625
        mac.say(.device)
        TestClock.advance(minutes: 0.25 / 60)
        mac.setVolume(0.622)
        #expect(host.popups.isEmpty)
        TestClock.advance(minutes: 2.0 / 60)
        mac.say(.volume)
        #expect(host.popups.isEmpty, "nor is it made up for later")
        mac.setVolume(0.7)
        #expect(host.popups.last?.kind == .level(0.7), "the user's own change shows as before")
    }

    @Test func aPausedIslandLeavesTheVolumeKeysToMacOS() {
        let host = FakeHost()
        let mac = host.services.scriptControls()
        mac.level = 0.5
        mac.isTrusted = true
        var paused = true
        let popups = SystemPopups(services: host.services, gate: host.gate, paused: { paused }) { host.show($0) }
        popups.follow(Config().popups)
        defer { popups.stop() }
        #expect(mac.press(.volumeUp(fine: false)) == false)
        #expect(mac.press(.mute) == false)
        #expect(mac.level == 0.5 && !mac.isMuted && host.popups.isEmpty)
        paused = false
        #expect(mac.press(.volumeUp(fine: false)))
        #expect(host.popups.last?.overFullscreen == true, "the answer to a key is seen in full screen too")
    }

    @Test func theVolumeKeysAreTakenOnlyWithThePermissionAndTheSetting() {
        let host = FakeHost()
        let (popups, mac) = made(host)
        #expect(!mac.listensToKeys, "not trusted: no key is listened to, and nothing asks for it")
        #expect(mac.press(.volumeUp(fine: false)) == false)
        mac.isTrusted = true
        popups.follow(Config().popups)
        #expect(popups.listening == ["audio", "power", "wireless", "keys"])
        #expect(mac.press(.volumeUp(fine: false)), "taken: macOS doesn't show its own popup as well")
        #expect(mac.level == 0.5625)
        #expect(host.popups.last?.kind == .level(0.5625))
        #expect(mac.press(.volumeDown(fine: true)))
        #expect(mac.level == 0.546875)
        #expect(mac.press(.mute) && mac.isMuted)
        #expect(host.popups.last?.body == "Muted")
        // Louder takes the mute away, as on a Mac.
        #expect(mac.press(.volumeUp(fine: false)) && !mac.isMuted)
        // Caps Lock is shown and never taken.
        #expect(mac.press(.capsLock(true)) == false)
        #expect(host.popups.last?.title == "On" && host.popups.last?.body == "Caps Lock")
        // An output without a level of its own is macOS' to answer.
        mac.level = nil
        #expect(mac.press(.volumeUp(fine: false)) == false)
        mac.level = 0.5
        // Without the Caps Lock popup it isn't listened to, and with it again it is.
        popups.follow(Config.parse("[popups]\ncaps_lock = false\n").0.popups)
        #expect(mac.takesKeys && !mac.hearsCapsLock)
        popups.follow(Config().popups)
        #expect(mac.takesKeys && mac.hearsCapsLock)
        // Switched off: the keys are macOS' again, though the level still shows when it changes.
        popups.follow(Config.parse("[popups]\ntake_volume_keys = false\ncaps_lock = false\n").0.popups)
        #expect(!mac.listensToKeys)
        popups.follow(Config.parse("[popups]\ntake_volume_keys = false\n").0.popups)
        #expect(mac.listensToKeys && !mac.takesKeys, "Caps Lock alone still needs the keys, but can't take any")
        let before = host.popups.count
        #expect(mac.press(.volumeUp(fine: false)) == false)
        #expect(host.popups.count == before && mac.level == 0.5)
        popups.stop()
        #expect(!mac.listensToKeys)
    }

    @MainActor @Test func thePermissionIsNoticedHoweverItWasGiven() {
        let host = FakeHost()
        let (popups, mac) = made(host)
        #expect(!mac.listensToKeys)
        // Given in System Settings: nobody tells Condu.
        mac.isTrusted = true
        RunLoop.main.run(until: Date(timeIntervalSinceNow: SystemPopups.trustEvery * 1.5))
        #expect(mac.takesKeys && popups.listening.contains("keys"))
        // Taken back and given again, the same.
        mac.loseTrust()
        mac.isTrusted = true
        RunLoop.main.run(until: Date(timeIntervalSinceNow: SystemPopups.trustEvery * 1.5))
        #expect(mac.takesKeys)
        popups.stop()
        mac.isTrusted = false
        popups.follow(PopupsConfig.none)
        mac.isTrusted = true
        RunLoop.main.run(until: Date(timeIntervalSinceNow: SystemPopups.trustEvery * 1.5))
        #expect(!mac.listensToKeys, "not wanted: not looked for either")
    }

    @Test func withoutThePermissionNoKeyIsHeldAnyLonger() {
        let host = FakeHost()
        let (popups, mac) = made(host)
        mac.isTrusted = true
        popups.follow(Config().popups)
        #expect(mac.takesKeys && popups.listening.contains("keys"))
        // Switched off in System Settings: noticed by the listener itself…
        mac.loseTrust()
        #expect(!mac.listensToKeys && !popups.listening.contains("keys"))
        mac.isTrusted = true
        popups.again()
        #expect(mac.takesKeys, "given again: the keys work again")
        // …and by every look at the permissions.
        mac.isTrusted = false
        popups.again()
        #expect(!mac.listensToKeys && !popups.listening.contains("keys"))
        popups.stop()
    }

    @Test func theChargerWifiAndBluetoothSayWhenTheyComeAndGo() {
        let host = FakeHost()
        let (popups, mac) = made(host, "[popups]\nwifi = true\nbluetooth_gone = true\n")
        #expect(popups.listening == ["audio", "power", "wifi", "wireless"], "the devices by name not before their list was used")
        mac.power = Battery(percent: 63, charging: false, pluggedIn: false)
        mac.sayPower()
        #expect(host.popups.isEmpty, "a percent less is no news")
        mac.power = Battery(percent: 63, charging: true, pluggedIn: true)
        mac.sayPower()
        #expect(host.popups.last?.title == "63%" && host.popups.last?.body == "Charger connected")
        mac.wifiName = nil
        mac.sayWifi()
        #expect(host.popups.last?.title == "Harbour Guest" && host.popups.last?.body == "Disconnected")
        mac.wifiName = "Cafe"
        mac.sayWifi()
        #expect(host.popups.last?.title == "Cafe" && host.popups.last?.body == "Connected")
        mac.sayWifi()
        #expect(host.popups.count == 3, "said once")
        // The Bluetooth list was used: from now on devices say when they come and go.
        host.keep("controls.json", ["bluetooth": true])
        NotificationCenter.default.post(name: ControlsPanel.usedBluetooth, object: nil)
        #expect(popups.listening == ["audio", "bluetooth", "power", "wifi"], "one way or the other, never both")
        mac.paired[0].connected = true
        mac.sayBluetooth()
        #expect(host.popups.last?.title == "Headphones" && host.popups.last?.body == "Connected")
        mac.paired[0].connected = false
        mac.sayBluetooth()
        #expect(host.popups.last?.body == "Disconnected")
        popups.follow(PopupsConfig.none)
        #expect(popups.listening.isEmpty && !mac.bluetoothWatched)
    }

    @Test func withoutThePermissionsWifiAndBluetoothAreSaidWithoutNames() {
        let host = FakeHost()
        let mac = host.services.scriptControls()
        mac.names = false
        mac.bluetoothPermission = .unasked
        mac.wifiName = "Harbour Guest"
        mac.paired = [BluetoothDevice(id: "aa-01", name: "Headphones", connected: false), BluetoothDevice(id: "aa-02", name: "Mouse", connected: true)]
        let popups = SystemPopups(services: host.services, gate: host.gate) { host.show($0) }
        popups.follow(Config.parse("[popups]\nwifi = true\nbluetooth_gone = true\n").0.popups)
        mac.sayWifi()
        mac.sayWireless()
        #expect(host.popups.isEmpty, "what was there at the start is no news")
        mac.wifiOn = false
        mac.sayWifi()
        #expect(host.popups.last?.title == "Wi-Fi" && host.popups.last?.body == "Disconnected")
        mac.wifiOn = true
        mac.sayWifi()
        #expect(host.popups.last?.title == "Wi-Fi" && host.popups.last?.body == "Connected")
        mac.sayWifi()
        #expect(host.popups.count == 2, "said once")
        // Location is allowed: the network's name is no news, the next change has it.
        mac.names = true
        mac.sayWifi()
        #expect(host.popups.count == 2)
        mac.wifiOn = false
        mac.sayWifi()
        #expect(host.popups.last?.title == "Harbour Guest" && host.popups.last?.body == "Disconnected")
        mac.paired[0].connected = true
        mac.sayWireless()
        #expect(host.popups.last?.title == "Bluetooth" && host.popups.last?.body == "Connected")
        mac.paired[0].connected = false
        mac.sayWireless()
        #expect(host.popups.last?.title == "Bluetooth" && host.popups.last?.body == "Disconnected")
        #expect(host.popups.count == 5)
        #expect(mac.bluetoothQuestions == 0 && !mac.bluetoothWatched && !mac.did.contains("devices"), "Bluetooth itself was left alone")
        popups.follow(Config.parse("[popups]\nbluetooth_gone = false\n").0.popups)
        mac.paired[1].connected = false
        mac.sayWireless()
        #expect(host.popups.count == 5, "a device going away is off by default")
        popups.stop()
        #expect(popups.listening.isEmpty)
    }

    /// With the real IOBluetooth the first call waits until the user has answered macOS.
    final class WaitsForTheAnswer: BluetoothSource {
        let mac: ScriptedControls
        init(_ mac: ScriptedControls) { self.mac = mac }
        var permission: Permission { mac.bluetoothPermission }
        var on: Bool? { mac.bluetoothOn }
        func devices() -> [BluetoothDevice] {
            mac.bluetoothPermission = .allowed
            return mac.devices()
        }
        func connect(_ id: String) -> Bool { mac.connect(id) }
        func disconnect(_ id: String) -> Bool { mac.disconnect(id) }
        func watch(_ changed: @escaping (()) -> Void) -> Int {
            mac.bluetoothPermission = .allowed
            return mac.watchBluetooth(changed)
        }
        func unwatch(_ token: Int) { mac.unwatch(token) }
    }

    /// In Settings with the island paused, `opened` is false: the tab stays closed, and only the popups listen from then on.
    @Test(arguments: [true, false]) func aPermissionGivenAgainWhileMacOSHeldTheCallReachesThePopups(_ opened: Bool) {
        let host = FakeHost()
        host.keep("controls.json", ["bluetooth": true])
        let (popups, mac) = made(host)
        mac.bluetoothPermission = .unasked
        host.services.slots["bluetooth"] = WaitsForTheAnswer(mac) as BluetoothSource
        popups.follow(Config.parse("").0.popups)
        #expect(popups.listening.contains("wireless") && !popups.listening.contains("bluetooth"))
        let panel = ControlsPanel(host: host)
        if opened { panel.opened() }
        panel.act(Action("ctl.tile", "bluetooth"))
        #expect((panel.debugState()["watching"] as? [String])?.isEmpty == !opened)
        #expect(popups.listening.contains("bluetooth") && !popups.listening.contains("wireless"))
        mac.paired[0].connected = true
        mac.sayBluetooth()
        #expect(host.popups.last?.title == "Headphones")
        if opened { panel.closed() }
        popups.stop()
    }
}
