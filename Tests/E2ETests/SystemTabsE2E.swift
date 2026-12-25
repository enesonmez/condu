// Screen time, the Task Manager and Notifications in the real app. Nothing
// of this Mac is read: which app is in front, what runs and what
// Notification Centre holds are told by the test (the app's `--e2e` mode
// uses scripted adapters for all three), and no app is ever really ended.

import AppKit
import Foundation
import Testing

@Suite(.serialized) struct SystemTabsE2E {
    private func near(_ value: Any?, _ wanted: Int, within: Int = 1500) -> Bool {
        guard let v = (value as? NSNumber)?.intValue else { return false }
        return abs(v - wanted) < within
    }

    @Test func theTaskManagerLooksAtTheMacOnlyOnceTheIslandHasOpened() throws {
        let app = try Condu(config: "[island]\nhover_delay_ms = 20\n")
        func looks() throws -> Int { try app.send("service", ["processes": [String: Any]()])["looks"] as? Int ?? -1 }
        try app.send("service", ["processes": ["apps": [["path": "/Applications/Browser.app/Contents/MacOS/Browser", "cpuMs": 300, "memoryMB": 400]]]])
        // The tab the pointer will open is this one.
        try app.open("taskmgr")
        #expect(try app.waitPanel("taskmgr") { $0["measured"] as? Bool == true })
        try app.send("close")
        let before = try looks()
        try app.send("hover", ["inside": true])
        #expect(try app.wait { $0.bool("open") })
        // Still on its way: nothing was measured yet. (On a Mac so slow that it has arrived already, this says nothing.)
        let moving = try app.state().bool("animating"), early = try looks()
        #expect(!moving || early == before, "\(early - before) looks while the island opened")
        #expect(try app.wait { !$0.bool("animating") })
        #expect(try app.waitPanel("taskmgr") { $0["measured"] as? Bool == true })
        #expect(try looks() >= before + 2)
    }

    @Test func screenTimeCountsTheAppInFrontAndKeepsNamesAndMinutesOnly() throws {
        let app = try Condu()
        try app.send("service", ["usage": ["front": "Code editor", "running": ["Code editor", "Browser"], "say": "front"]])
        for _ in 0..<8 { try app.send("clock", ["advance": 15.0]) }
        try app.send("service", ["usage": ["front": "Browser", "say": "front"]])
        for _ in 0..<4 { try app.send("clock", ["advance": 15.0]) }
        try app.open("screentime")
        var t = try app.panel("screentime")
        #expect(near(t["totalMs"], 180_000))
        #expect(t["apps"] as? Int == 2 && t.string("shown") == "today" && t.bool("counting"))
        #expect(pictureHasContent(try app.shot()))
        try app.click("time.week")
        #expect(try app.panel("screentime").string("shown") == "week")
        #expect(pictureHasContent(try app.shot()))
        // Nobody there: nothing is counted. The screen off: counting stops and the file is written.
        try app.send("service", ["usage": ["idleMs": 600_000]])
        for _ in 0..<4 { try app.send("clock", ["advance": 15.0]) }
        #expect(near(try app.panel("screentime")["weekMs"], 180_000))
        try app.send("service", ["usage": ["idleMs": 0, "say": "away"]])
        #expect(try app.panel("screentime").bool("counting") == false)
        let kept = try String(contentsOf: app.data.appendingPathComponent("screentime.json"), encoding: .utf8)
        #expect(kept.contains("Code editor") && kept.contains("Browser"))
        // After a restart it is all still there.
        try app.restart()
        try app.open("screentime")
        t = try app.panel("screentime")
        #expect(near(t["totalMs"], 180_000) && t["apps"] as? Int == 2)
        // The bin forgets everything, on the second click only.
        try app.click("time.clear")
        t = try app.panel("screentime")
        #expect(t.bool("clearAsked") && t["apps"] as? Int == 2)
        try app.click("time.clear")
        #expect(try app.panel("screentime")["weekMs"] as? Int == 0)
        #expect(pictureHasContent(try app.shot()))
        // With the tab switched off nothing is counted at all.
        try app.writeConfig("panels = [\"notes\"]\n")
        #expect(try app.wait { $0.strings("tabs") == ["notes"] })
        #expect(try app.send("service", ["usage": [:] as [String: Any]]).bool("watched") == false)
    }

    static let apps: [[String: Any]] = [
        ["path": "/Applications/Browser.app/Contents/MacOS/Browser", "cpuMs": 400, "memoryMB": 1400],
        ["path": "/Applications/Browser.app/Contents/Frameworks/Helper.app/Contents/MacOS/Helper", "cpuMs": 800, "memoryMB": 900],
        ["path": "/Applications/Code editor.app/Contents/MacOS/Editor", "cpuMs": 2000, "memoryMB": 700],
        ["path": "/Applications/Chat.app/Contents/MacOS/Chat", "cpuMs": 40, "memoryMB": 300],
        ["path": "/usr/libexec/indexer", "cpuMs": 100, "memoryMB": 50],
    ]

    @Test func theTaskManagerMeasuresOnlyWhileOpenAndEndsAnAppOnlyAfterItIsAskedTwice() throws {
        let app = try Condu()
        try app.send("service", ["processes": ["apps": Self.apps, "endable": ["/Applications/Chat.app", "/Applications/Browser.app"],
                                               "stubborn": ["/Applications/Chat.app"]]])
        #expect(try app.panel("taskmgr").bool("measuring") == false, "closed, the Mac is not measured")
        try app.open("taskmgr")
        #expect(try app.waitPanel("taskmgr") { $0.bool("measured") })
        var t = try app.panel("taskmgr")
        #expect(t["rows"] as? Int == 4, "a browser and its helper are one row")
        #expect(t.string("sort") == "cpu" && t.string("first") == "Code editor")
        #expect(t["cpu"] as? Int == 25)
        #expect(pictureHasContent(try app.shot()))
        try app.click("task.sort:memory")
        #expect(try app.readConfig().contains("sort = \"memory\""))
        #expect(try app.waitPanel("taskmgr") { $0.string("first") == "Browser" })
        try app.type("task.find", "cha")
        t = try app.panel("taskmgr")
        #expect(t["shown"] as? Int == 1 && t.string("first") == "Chat")
        // What is not an app of the user's own has no button, and asking by name does nothing.
        #expect(!(try app.state().strings("hits").contains("task.end:/usr/libexec/indexer")))
        _ = try app.panel("taskmgr", act: "task.end:/usr/libexec/indexer")
        #expect(try app.panel("taskmgr").string("end") == "idle")
        // Ending Chat: asked, confirmed, then (it doesn't quit) forced only after a second yes.
        try app.click("task.end:/Applications/Chat.app")
        #expect(try app.panel("taskmgr").string("end") == "confirm")
        #expect(try app.send("service", ["processes": [:] as [String: Any]]).strings("quits").isEmpty)
        #expect(pictureHasContent(try app.shot()))
        try app.click("task.confirm")
        var said = try app.send("service", ["processes": [:] as [String: Any]])
        #expect(said.strings("quits") == ["/Applications/Chat.app"] && said.strings("forced").isEmpty)
        #expect(try app.waitPanel("taskmgr", 8) { $0.string("end") == "offerForce" })
        said = try app.send("service", ["processes": [:] as [String: Any]])
        #expect(said.strings("forced").isEmpty, "offered, not done")
        try app.click("task.force")
        said = try app.send("service", ["processes": [:] as [String: Any]])
        #expect(said.strings("forced") == ["/Applications/Chat.app"])
        #expect(try app.waitPanel("taskmgr", 5) { $0.string("end") == "idle" })
        // Closing the island stops the measuring.
        try app.send("close")
        #expect(try app.panel("taskmgr").bool("measuring") == false)
    }

    @Test func notificationsAreOffUntilSwitchedOnAndThenListedAndSaid() throws {
        let app = try Condu()
        try app.open("notifications")
        var n = try app.panel("notifications")
        #expect(n.bool("system") == false)
        #expect(try app.send("service", ["notices": [:] as [String: Any]])["reads"] as? Int == 0, "the centre is not read before the user says so")
        #expect(pictureHasContent(try app.shot()))
        // Switched on, macOS says no: the tab says how to allow it.
        try app.send("service", ["notices": ["problem": "needsAccess"]])
        try app.click("notice.enable")
        #expect(try app.readConfig().contains("system = true"))
        #expect(try app.waitPanel("notifications") { $0.string("problem") == "needsAccess" })
        try app.click("notice.settings")
        #expect(try app.opened() == ["x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"])
        #expect(pictureHasContent(try app.shot()))
        // Allowed: what the centre holds is listed, by app.
        try app.send("service", ["notices": ["list": [["id": 1, "app": "Chat", "title": "Sam", "body": "Lunch?"], ["id": 2, "app": "Mail", "title": "Invoice", "body": "Due Friday"]],
                                             "say": true]])
        #expect(try app.waitPanel("notifications") { $0["count"] as? Int == 2 })
        n = try app.panel("notifications")
        #expect(n["groups"] as? Int == 2 && n["problem"] == nil)
        #expect(pictureHasContent(try app.shot()))
        // A new one with the island closed: the island says it, and counts it until the tab is opened.
        try app.send("close")
        try app.send("service", ["notices": ["list": [["id": 3, "app": "Chat", "title": "Mira", "body": "The icons are in"], ["id": 1, "app": "Chat", "title": "Sam", "body": "Lunch?"],
                                                      ["id": 2, "app": "Mail", "title": "Invoice", "body": "Due Friday"]], "say": true]])
        #expect(try app.wait { $0.dict("popup").string("title") == "Chat: Mira" })
        #expect(try app.panel("notifications")["unread"] as? Int == 1)
        let s = try app.click("popup")
        #expect(s.bool("open") && s.string("tab") == "notifications")
        #expect(try app.panel("notifications")["unread"] as? Int == 0)
        // Closing one takes it off this list only.
        try app.click("notice.close:3")
        #expect(try app.panel("notifications")["count"] as? Int == 2)
        // A reminder of Condu's own is kept here too.
        try app.open("calendar")
        try app.type("cal.new", "tea in 1 minute", commit: true)
        try app.send("close")
        try app.send("clock", ["advance": 65.0])
        #expect(try app.panel("notifications")["own"] as? Int == 1)
        // Of a notification only which were closed is written to disk, by number and time.
        #expect(app.dataFiles().filter { $0.lowercased().contains("notif") || $0.lowercased().contains("notice") } == ["notices-closed.json"])
        let kept = try String(contentsOf: app.data.appendingPathComponent("notices-closed.json"), encoding: .utf8)
        #expect(!kept.contains("Mira") && !kept.contains("Chat") && !kept.contains("icons"))
    }

    @Test func aNotificationReadElsewhereLeavesTheCountAndOneClosedStaysClosedAfterARestart() throws {
        let app = try Condu(config: "[notifications]\nsystem = true\n")
        func say(_ ids: [Int]) throws {
            let all: [Int: [String: Any]] = [1: ["id": 1, "app": "Chat", "title": "Sam", "body": "Lunch?", "at": 1_000.0],
                                             2: ["id": 2, "app": "Mail", "title": "Invoice", "body": "Due Friday", "at": 2_000.0],
                                             3: ["id": 3, "app": "Chat", "title": "Mira", "body": "The icons are in", "at": 3_000.0]]
            try app.send("service", ["notices": ["list": ids.compactMap { all[$0] }, "say": true]])
        }
        // Three come with the island closed; one of them is read in its app.
        try say([1, 2, 3])
        #expect(try app.waitPanel("notifications") { $0["unread"] as? Int == 3 })
        try say([1, 3])
        #expect(try app.waitPanel("notifications") { $0["unread"] as? Int == 2 && $0["count"] as? Int == 2 })
        // One is closed in the tab; Condu quits and starts again while the centre still holds it.
        try app.open("notifications")
        try app.click("notice.close:3")
        #expect(try app.panel("notifications")["kept"] as? Int == 1)
        // (Switched off meanwhile, so that the scripted centre is told what it holds before it is read again.)
        try app.writeConfig("[notifications]\nsystem = false\n")
        #expect(try app.waitPanel("notifications") { $0["system"] as? Bool == false })
        try app.restart()
        try say([1, 3])
        try app.writeConfig("[notifications]\nsystem = true\n")
        try app.open("notifications")
        #expect(try app.waitPanel("notifications") { $0["primed"] as? Bool == true && $0["count"] as? Int == 1 })
        #expect(try app.panel("notifications")["kept"] as? Int == 1)
        #expect(pictureHasContent(try app.shot()))
    }
}
