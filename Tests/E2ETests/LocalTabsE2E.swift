// Notes, Todo and Calendar in the real app: written by typing into the real
// fields, kept over a restart, and said by the island when their time comes.

import Foundation
import Testing

@Suite(.serialized) struct LocalTabsE2E {
    @Test func aNoteIsWrittenSavedAndThereAfterARestart() throws {
        let app = try Condu()
        let s = try app.open("notes")
        let field = try #require(s.strings("fields").first { $0.hasPrefix("note.") })
        try app.type(field, "Paint for the fence\ntwo tins, dark green")
        #expect(try app.panel("notes")["count"] as? Int == 1)
        try app.send("close")
        let file = app.data.appendingPathComponent("notes.json")
        #expect(try String(contentsOf: file, encoding: .utf8).contains("Paint for the fence"))

        try app.restart()
        try app.open("notes")
        #expect(try app.panel("notes")["count"] as? Int == 1)
        #expect(pictureHasContent(try app.shot()))

        // A second note, then the first one is deleted.
        try app.click("note.new")
        let fresh = try #require(try app.state().strings("fields").first { $0.hasPrefix("note.") && $0 != field })
        try app.type(fresh, "Second note")
        #expect(try app.panel("notes")["count"] as? Int == 2)
        try app.click("note.delete")
        #expect(try app.panel("notes")["count"] as? Int == 2, "it asks first")
        try app.click("note.delete")
        #expect(try app.panel("notes")["count"] as? Int == 1)
        try app.send("close")
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains("Paint for the fence") && !text.contains("Second note"))
    }

    @Test func aNoteThatCannotBeWrittenIsSaidAndKeptOnceItCan() throws {
        let app = try Condu(), fm = FileManager.default
        let field = try #require(try app.open("notes").strings("fields").first { $0.hasPrefix("note.") })
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: app.data.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: app.data.path) }
        try app.type(field, "Paint for the fence")
        try app.send("close")
        #expect(try app.wait { $0.dict("popup").string("title") == "That couldn't be saved" })
        let file = app.data.appendingPathComponent("notes.json")
        #expect(!fm.fileExists(atPath: file.path))
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: app.data.path)
        app.stop()
        #expect(try String(contentsOf: file, encoding: .utf8).contains("Paint for the fence"), "at the latest when Condu quits")
    }

    @Test func tasksAreAddedTickedAndKept() throws {
        let app = try Condu()
        try app.open("todo")
        try app.type("todo.new", "pay rent friday", commit: true)
        try app.type("todo.new", "buy milk", commit: true)
        var t = try app.panel("todo")
        #expect(t["open"] as? Int == 2)
        #expect(t["dated"] as? Int == 1)
        // The line is empty again for the next one.
        try app.type("todo.new", "", commit: true)
        #expect(try app.panel("todo")["open"] as? Int == 2)

        let toggle = try #require(try app.state().strings("hits").first { $0.hasPrefix("todo.toggle:") })
        try app.click(toggle)
        t = try app.panel("todo")
        #expect(t["open"] as? Int == 1 && t["done"] as? Int == 1)

        try app.restart()
        try app.open("todo")
        t = try app.panel("todo")
        #expect(t["open"] as? Int == 1 && t["done"] as? Int == 1)
        try app.click("todo.fold")
        try app.click("todo.clear")
        #expect(try app.panel("todo")["done"] as? Int == 0)
    }

    @Test func aReminderIsSaidWhenItsTimeComesWhileTheIslandIsClosed() throws {
        let app = try Condu()
        try app.open("calendar")
        try app.type("cal.new", "call mum", commit: true)
        #expect(try app.panel("calendar")["problem"] as? Bool == true, "no time in it")
        try app.type("cal.new", "tea in 10 minutes", commit: true)
        var c = try app.panel("calendar")
        #expect(c["reminders"] as? Int == 1)
        #expect(c["armed"] as? Bool == true)
        try app.send("close")
        try app.open("notes")
        try app.send("close")

        try app.send("clock", ["advance": 9.0 * 60])
        #expect(try app.state()["popup"] == nil)
        let said = try app.send("clock", ["advance": 70.0])
        #expect(said.dict("popup").string("title") == "Tea")
        #expect(pictureHasContent(try app.shot()))
        // A click on it opens the Calendar tab, and the count is gone.
        let s = try app.click("popup")
        #expect(s.bool("open") && s.string("tab") == "calendar")
        c = try app.panel("calendar")
        #expect(c["unseen"] as? Int == 0 && c["coming"] as? Int == 0)
    }

    @Test func aReminderMissedWhileCondulWasOffIsSaidAtTheNextStart() throws {
        // Ten minutes ago, as minutes of local time since 1970.
        let now = Date()
        let minutes = Int((now.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: now))) / 60) - 10
        let app = try Condu(files: ["reminders.json": "[{\"what\":\"Take the bread out\",\"at\":\(minutes)}]"])
        #expect(try app.wait(3) { $0.dict("popup").string("title") == "Take the bread out" })
        #expect(try app.panel("calendar")["unseen"] as? Int == 1)
        try app.restart()
        usleep(300_000)
        #expect(try app.state()["popup"] == nil, "said only once")
    }

    @Test func theClosedIslandCountsDownToWhatComesNext() throws {
        let app = try Condu(config: "[island]\nidle = \"clock\"\n")
        try app.open("calendar")
        try app.type("cal.new", "tea in 70 minutes", commit: true)
        #expect(try app.send("close").string("size") == "idle", "more than an hour: the clock")
        try app.send("clock", ["advance": 11.0 * 60])
        #expect(try app.wait { $0.string("size") == "collapsed" })
        #expect(pictureHasContent(try app.shot()))
        // Its time has come: it is said, and then the clock is back.
        #expect(try app.send("clock", ["advance": 60.0 * 60]).dict("popup").string("title") == "Tea")
        try app.send("clock", ["advance": 30.0])
        #expect(try app.wait { $0["popup"] == nil && $0.string("size") == "idle" })
    }

    @Test func aReminderThatComesWhileTheIslandIsOpenWaitsUntilItCloses() throws {
        let app = try Condu()
        try app.open("calendar")
        try app.type("cal.new", "stretch in 5 minutes", commit: true)
        try app.open("notes")
        try app.send("clock", ["advance": 5.0 * 60 + 5])
        #expect(try app.state()["popup"] == nil)
        let s = try app.send("close")
        #expect(s.dict("popup").string("title") == "Stretch")
    }

    @Test func theCalendarWalksThroughMonthsAndDays() throws {
        let app = try Condu()
        try app.open("calendar")
        let first = try app.panel("calendar")
        try app.click("cal.next")
        try app.click("cal.next")
        #expect(try app.panel("calendar")["month"] as? String != first["month"] as? String)
        try app.click("cal.today")
        #expect(try app.panel("calendar")["month"] as? String == first["month"] as? String)
        try app.send("key", ["key": "right"])
        #expect(try app.panel("calendar")["picked"] as? String != first["picked"] as? String)
    }
}
