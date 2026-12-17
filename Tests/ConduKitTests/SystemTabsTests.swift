import AppKit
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
        #expect(Draw.click(panel, p, "time.week"))
        #expect(panel.debugState()["shown"] as? String == "week")
        p = Draw.panel(panel, "screentime/week")
        Draw.panel(panel, "screentime/week-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "time.day:\(today - 3)"))
        #expect(panel.debugState()["shown"] as? String == "day 3")
        Draw.panel(panel, "screentime/a-day")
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
        inTurkish { Draw.panel(panel, "tr/screentime-clear-narrow", w: Draw.narrow.w) }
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
        s.cpuBusy = 1000 + n * 37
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
        source.samples = (1...40).map { TaskManagerTab.sample(UInt64($0)) }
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
        for _ in 0..<12 { panel.measure() }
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

    @Test func theRealMacCanBeMeasured() {
        // Counts only: which programs run on this Mac is not looked at.
        let source = MacProcesses()
        let first = source.sample()
        Thread.sleep(forTimeInterval: 0.25)
        let second = source.sample()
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
        panel.configChanged()
        #expect(host.popups.map(\.title) == ["Calendar: Stand-up"], "one popup for what came in; nothing from the muted app")
        #expect(host.popups.first?.action == Action("tab", "notifications"))
        #expect(panel.badge == 1, "the muted one is listed but not counted as news")
        #expect(host.liveChanges >= 1)
        panel.configChanged()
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
        // Closing one takes it off the list; the centre is never told.
        #expect(Draw.click(panel, p, "notice.close:14"))
        #expect(panel.debugState()["count"] as? Int == 3)
        panel.configChanged()
        #expect(panel.debugState()["count"] as? Int == 3, "it stays closed while the centre still holds it")
        // The bell mutes an app, and unmutes it.
        #expect(Draw.click(panel, p, "notice.mute:Chat"))
        #expect(host.sets.last == "notifications.mute=[\"Mail\", \"Chat\"]")
        Draw.panel(panel, "notifications/muted")
        panel.act(Action("notice.mute", "mail"))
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
        panel.configChanged()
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
        try Data("plain text".utf8).write(to: folder.appendingPathComponent("text"))
        if case .success = MacNotices(file: folder.appendingPathComponent("text")).read() { Issue.record("read a text file as the centre's") }
    }
}
