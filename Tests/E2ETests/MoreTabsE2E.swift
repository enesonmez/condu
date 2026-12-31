// Search, AI, the File shelf, the Clipboard and the Widgets in the real app.
// Nothing of the user's is read or changed: the app watches a clipboard of
// the test's own, files are not searched for, and what would be opened or
// played is only written down.

import AppKit
import Foundation
import Testing

extension Condu {
    /// The test's own clipboard, the one this run's app watches.
    var board: NSPasteboard { NSPasteboard(name: NSPasteboard.Name(boardName)) }

    func copy(_ text: String, concealed: Bool = false) {
        let b = board
        b.clearContents()
        if concealed { b.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) }
        b.setString(text, forType: .string)
    }

    /// What the app was asked to open since the last look.
    func opened() throws -> [String] { try send("opened").strings("urls") }

    /// Waits until the tab says `test` of itself.
    func waitPanel(_ tab: String, _ seconds: Double = 5, _ test: ([String: Any]) -> Bool) throws -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if test(try panel(tab)) { return true }
            usleep(60_000)
        }
        return test(try panel(tab))
    }
}

@Suite(.serialized) struct MoreTabsE2E {
    static let noFiles = "[search]\nfiles = false\n"

    @Test func searchFindsAnAppOpensItAndRemembersIt() throws {
        let app = try Condu(config: Self.noFiles)
        try app.open("search")
        #expect(try app.state().strings("fields") == ["search.q"])
        #expect(try app.waitPanel("search") { ($0["apps"] as? Int ?? 0) > 5 }, "the apps of this Mac are read")
        try app.type("search.q", "calculator")
        var s = try app.panel("search")
        // Its name is in the Mac's language; it is found by the name of its file as well.
        let found = try #require(s.strings("results").first)
        #expect(found.hasPrefix("app:"))
        #expect(s.strings("results").last == "web:calculator")
        #expect(pictureHasContent(try app.shot()))
        let after = try app.send("key", ["key": "enter"])
        #expect(after.bool("used"))
        #expect(!after.bool("open"), "the island closes once something was opened")
        let opened = try app.opened()
        #expect(opened.count == 1 && opened.first?.contains("/Calculator.app") == true)

        // The next time, and after a restart, it is offered without typing.
        try app.open("search")
        #expect(try app.panel("search").strings("results") == [found])
        try app.restart()
        try app.open("search")
        s = try app.panel("search")
        #expect(s.strings("results") == [found])
        #expect(s["recents"] as? Int == 1)
    }

    @Test func pickedAppsWaitInARowAndOneClickOpensThem() throws {
        let app = try Condu(config: Self.noFiles)
        try app.open("search")
        #expect(try app.waitPanel("search") { ($0["apps"] as? Int ?? 0) > 5 })
        try app.click("search.pick")
        try app.type("search.q", "calculator")
        try app.send("key", ["key": "enter"])
        // (Nothing is opened while apps are picked, and the island stays open.)
        #expect(try app.state().bool("open") && app.opened().isEmpty)
        try app.type("search.q", "textedit")
        try app.click(#require(try app.state().strings("hits").first { $0.hasPrefix("search.open:") }))
        try app.click("search.picked")
        let row = try app.panel("search").strings("row")
        #expect(row.count == 2)
        #expect(pictureHasContent(try app.shot()))

        // The first one is dragged behind the second: it opens nothing.
        let first = try #require(try app.state().strings("hits").first { $0.hasPrefix("search.app:") && $0.hasSuffix("/Calculator.app") })
        try app.send("press", ["action": first, "fraction": 1.5])
        #expect(try app.panel("search").strings("row") == [row[1], row[0]])
        #expect(try app.state().bool("open") && app.opened().isEmpty)

        // After a restart they are there, and a click opens one.
        try app.restart()
        try app.open("search")
        #expect(try app.panel("search").strings("row") == [row[1], row[0]])
        #expect(try app.click(first).bool("open") == false)
        let opened = try app.opened()
        #expect(opened.count == 1 && opened[0].hasSuffix("/Calculator.app/") || opened[0].hasSuffix("/Calculator.app"))
        #expect(app.dataFiles().contains("apps.json"))
    }

    @Test func searchAnswersASumAndFindsASettingsPage() throws {
        let app = try Condu(config: Self.noFiles)
        defer { app.board.releaseGlobally() }
        try app.open("search")
        try app.type("search.q", "12*7+3")
        #expect(try app.panel("search").strings("results") == ["answer:87", "web:12*7+3"])
        try app.send("key", ["key": "enter"])
        #expect(app.board.string(forType: .string) == "87", "Return copies the answer")
        #expect(try app.wait { !$0.bool("open") && $0.dict("popup").string("title") == "Copied" }, "the island closes and says so")
        #expect(try app.opened().isEmpty)

        try app.open("search")
        try app.type("search.q", "bluetooth")
        #expect(try app.panel("search").strings("results").contains("page:Bluetooth"))
        try app.send("key", ["key": "down"])
        try app.send("key", ["key": "up"])
        let page = try #require(try app.state().strings("hits").first { $0.hasPrefix("search.open:") })
        try app.click(page)
        let opened = try app.opened()
        #expect(opened.count == 1 && opened[0].hasPrefix("x-apple.systempreferences:com.apple."))

        // Words that are nothing on this Mac go to the web, only when picked.
        try app.open("search")
        try app.type("search.q", "zzqx made up words", commit: true)
        #expect(try app.opened() == ["https://www.google.com/search?q=zzqx%20made%20up%20words"])
    }

    @Test func theSearchKeyOpensSearchWithTheKeyboard() throws {
        let app = try Condu(config: Self.noFiles)
        try app.open("notes")
        try app.send("close")
        let r = try app.send("service", ["hotkey": "search"])
        let s = try app.state()
        #expect(s.bool("open") && s.string("tab") == "search")
        // Give the field its turn to be put in place and take the keyboard.
        _ = try app.wait(2) { _ in (try? app.send("service", ["hotkey": "none"]).bool("keyboard")) == true }
        _ = r
        // The same key closes it again.
        try app.send("service", ["hotkey": "search"])
        #expect(!(try app.state().bool("open")))
    }

    @Test func theShortcutsForTextWorkInTheIslandsFields() throws {
        let app = try Condu(config: Self.noFiles)
        try app.send("service", ["hotkey": "search"])
        #expect(try app.wait(5) { _ in (try? app.send("service", ["hotkey": "none"]).bool("keyboard")) == true })
        for (c, code) in [("h", 4), ("a", 0), ("t", 17)] { try app.send("keyboard", ["char": c, "code": code]) }
        #expect(try app.panel("search").string("query") == "hat")
        // ⌘A, then one key in place of it all; ⌘Z takes it back.
        try app.send("keyboard", ["char": "a", "code": 0, "command": true])
        try app.send("keyboard", ["char": "x", "code": 7])
        #expect(try app.panel("search").string("query") == "x")
        try app.send("keyboard", ["char": "z", "code": 6, "command": true])
        // (To "hat", or to nothing: keys sent this fast are now and then one step for macOS, a person's never.)
        #expect(["hat", ""].contains(try app.panel("search").string("query")))
    }

    @Test func theIslandStaysOpenWhileAnEmojiIsPickedForAField() throws {
        let app = try Condu(config: Self.noFiles)
        func typing() throws -> Bool { try app.wait(5) { _ in (try? app.send("service", ["hotkey": "none"]).bool("keyboard")) == true } }
        try app.send("service", ["hotkey": "search"])
        #expect(try typing())
        // Another window takes the keyboard, as macOS' one for emoji does, and the pointer goes there.
        try app.send("emoji", ["on": true])
        try app.send("hover", ["inside": true])
        try app.send("settings", ["open": true])
        try app.send("hover", ["inside": false])
        Thread.sleep(forTimeInterval: 1.2)
        #expect(try app.state().bool("open"))
        // It is gone: the field has the keyboard again.
        try app.send("emoji", ["on": false])
        #expect(try typing() && app.state().bool("open"))
        // Any other window that takes the keyboard lets the island close.
        try app.send("settings", ["open": false])
        try app.send("settings", ["open": true])
        try app.send("hover", ["inside": true])
        try app.send("hover", ["inside": false])
        #expect(try app.wait(5) { !$0.bool("open") })
    }

    @Test func anAssistantIsOpenedAndTheListFollowsTheSettings() throws {
        let app = try Condu()
        try app.open("ai")
        #expect(try app.panel("ai").strings("tiles").count == 14)
        #expect(pictureHasContent(try app.shot()))
        let s = try app.click("ai.open:1")
        #expect(!s.bool("open"))
        #expect(try app.opened() == ["https://claude.ai/"])

        try app.writeConfig("[ai]\nshow = [\"gemini\", \"claude\"]\n\n[[ai.apps]]\nname = \"Local helper\"\ntarget = \"http://localhost:8080/\"\n")
        #expect(try app.waitPanel("ai") { $0.strings("tiles") == ["Claude", "Gemini", "Local helper"] })
        try app.open("ai")
        try app.click("ai.open:2")
        #expect(try app.opened() == ["http://localhost:8080/"])
    }

    @Test func droppedFilesWaitOnTheShelfAndAreKept() throws {
        let app = try Condu()
        let dir = app.root.appendingPathComponent("files")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let files = ["report.txt", "photo.jpg", "plan.md"].map { dir.appendingPathComponent($0) }
        for f in files { try Data("made up".utf8).write(to: f) }

        // Held over the closed island, files open it on the shelf.
        try app.open("notes")
        try app.send("close")
        let s = try app.send("drop", ["paths": files.map(\.path)])
        #expect(s.bool("open") && s.string("tab") == "shelf")
        var shelf = try app.panel("shelf")
        #expect(shelf["count"] as? Int == 3)
        #expect(shelf.strings("names") == ["report.txt", "photo.jpg", "plan.md"])
        #expect(pictureHasContent(try app.shot()))
        // Dropping one of them again adds nothing.
        try app.send("drop", ["paths": [files[0].path]])
        #expect(try app.panel("shelf")["count"] as? Int == 3)

        try app.click("shelf.mode:move")
        try app.click("shelf.item:\(files[1].path)")
        #expect(try app.opened() == ["reveal " + files[1].path])
        try app.click("shelf.remove:\(files[0].path)")
        try app.restart()
        try app.open("shelf")
        shelf = try app.panel("shelf")
        #expect(shelf.strings("names") == ["photo.jpg", "plan.md"])
        #expect(shelf["move"] as? Bool == true)
        #expect(files.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }, "the files themselves are never touched")

        // A file deleted elsewhere is gone from the shelf the next time it is looked at.
        try FileManager.default.removeItem(at: files[1])
        try app.send("close")
        try app.open("shelf")
        #expect(try app.waitPanel("shelf") { $0.strings("names") == ["plan.md"] })
        try app.click("shelf.clear")
        #expect(try app.panel("shelf")["count"] as? Int == 0)
        #expect(FileManager.default.fileExists(atPath: files[2].path))
    }

    @Test func whatIsCopiedIsKeptAndCanBeCopiedBack() throws {
        let app = try Condu()
        defer { app.board.releaseGlobally() }
        #expect(try app.panel("clipboard")["watching"] as? Bool == true)
        app.copy("first made-up line")
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 1 })
        app.copy("https://example.org/page")
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 2 })
        // A password manager's copy is not kept.
        app.copy("made-up-secret-1", concealed: true)
        usleep(1_600_000)
        var c = try app.panel("clipboard")
        #expect(c["count"] as? Int == 2 && c["secret"] as? Int == 0)
        #expect((c["kinds"] as? [String: Int]) == ["text": 1, "link": 1])

        try app.open("clipboard")
        #expect(pictureHasContent(try app.shot()))
        try app.type("clip.q", "made-up")
        #expect(try app.panel("clipboard")["shown"] as? Int == 1)
        try app.type("clip.q", "")
        try app.click("clip.tab:links")
        #expect(try app.panel("clipboard")["shown"] as? Int == 1)
        try app.click("clip.tab:all")

        // The older one is copied back: it is on the clipboard, the island says so, nothing is doubled.
        let rows = try app.state().strings("hits").filter { $0.hasPrefix("clip.copy:") }
        #expect(rows.count == 2)
        let s = try app.click(rows[1])
        #expect(app.board.string(forType: .string) == "first made-up line")
        #expect(s.dict("popup").string("title") == "Copied")
        #expect(try app.waitPanel("clipboard", 2) { $0["count"] as? Int == 2 })

        try app.restart()
        c = try app.panel("clipboard")
        #expect(c["count"] as? Int == 2, "the history is there after a restart")
        let text = try String(contentsOf: app.data.appendingPathComponent("clipboard.json"), encoding: .utf8)
        #expect(!text.contains("made-up-secret-1"))
        try app.open("clipboard")
        let pin = try #require(try app.state().strings("hits").first { $0.hasPrefix("clip.pin:") })
        try app.click(pin)
        try app.click("clip.clear")
        #expect(try app.panel("clipboard")["count"] as? Int == 2, "it asks first")
        try app.click("clip.clear")
        c = try app.panel("clipboard")
        #expect(c["count"] as? Int == 1 && c["pinned"] as? Int == 1)
    }

    @Test func privateCopiesAreSealedWhenTheyAreKept() throws {
        let app = try Condu(config: "[clipboard]\nkeep_private = true\n")
        defer { app.board.releaseGlobally() }
        app.copy("made-up-secret-2", concealed: true)
        #expect(try app.waitPanel("clipboard") { $0["secret"] as? Int == 1 })
        try app.send("close")
        try app.restart()
        let text = try String(contentsOf: app.data.appendingPathComponent("clipboard.json"), encoding: .utf8)
        #expect(!text.contains("made-up-secret-2"), "never in the clear on disk")
        #expect(app.dataFiles().contains("seal.key"), "with a data folder of its own the key is a file there, not in the Keychain")

        app.copy("something else")
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 2 })
        try app.open("clipboard")
        let rows = try app.state().strings("hits").filter { $0.hasPrefix("clip.copy:") }
        try app.click(try #require(rows.last))
        #expect(app.board.string(forType: .string) == "made-up-secret-2", "opened again with the key after a restart")
        #expect(try app.waitPanel("clipboard", 2) { $0["count"] as? Int == 2 })
    }

    @Test func clipboardHistoryCanBeSwitchedOffAndOn() throws {
        let app = try Condu(config: "[clipboard]\nenabled = false\n")
        defer { app.board.releaseGlobally() }
        #expect(try app.panel("clipboard")["watching"] as? Bool == false)
        app.copy("copied while it was off")
        usleep(1_200_000)
        #expect(try app.panel("clipboard")["count"] as? Int == 0)
        try app.open("clipboard")
        try app.click("clip.enable")
        #expect(try app.waitPanel("clipboard") { $0["watching"] as? Bool == true })
        #expect(try app.readConfig().contains("enabled = true"))
        usleep(1_200_000)
        #expect(try app.panel("clipboard")["count"] as? Int == 0, "what was copied before is not taken afterwards")
        app.copy("copied while it was on")
        #expect(try app.waitPanel("clipboard") { $0["count"] as? Int == 1 })
        #expect(try app.send("setting", ["id": "clipboard.enabled", "value": false]).bool("written"))
        app.copy("copied once it was off again")
        usleep(1_200_000)
        #expect(try app.panel("clipboard")["count"] as? Int == 1)
    }

    @Test func aTimerRunsOnTheClosedIslandAndSaysWhenItIsOver() throws {
        let app = try Condu()
        try app.open("widgets")
        #expect(try app.waitPanel("widgets") { ($0["drives"] as? Int ?? 0) >= 1 }, "this Mac's own disk is listed")
        var w = try app.panel("widgets")
        #expect(w.string("timer") == "idle")
        #expect(pictureHasContent(try app.shot()))
        try app.click("timer.set:15")
        try app.click("timer.less")
        try app.click("timer.start")
        w = try app.panel("widgets")
        #expect(w.string("timer") == "running" && w["totalMs"] as? Int == 14 * 60_000)

        // Closed, the island keeps showing it: wider than the bare notch, and drawn.
        let closed = try app.send("close")
        #expect(closed.string("size") == "collapsed")
        #expect(pictureHasContent(try app.shot("closed.png")))

        try app.restart()
        #expect(try app.panel("widgets").string("timer") == "running", "it goes on after a restart")
        try app.send("clock", ["advance": 13 * 60.0])
        #expect(try app.state().dict("popup").isEmpty)
        let s = try app.send("clock", ["advance": 61.0])
        #expect(s.dict("popup").string("title") == "Time is up")
        #expect(try app.opened() == ["sound Glass"])
        #expect(try app.panel("widgets").string("timer") == "ended")
        // With nothing going on, the island is back to its clock.
        try app.send("clock", ["advance": 30.0])
        #expect(try app.wait(3) { $0.string("size") == "idle" })
    }
}
