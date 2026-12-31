// The island itself, end to end: where it sits on this Mac, opening and
// closing, tabs, popups, settings and what it leaves on disk.

import ConduCore
import Foundation
import ImageIO
import Testing

@Suite(.serialized) struct ShellE2E {
    @Test func startsAndSitsAtTheTopCentreOfTheScreen() throws {
        let app = try Condu()
        let s = try app.state()
        let screen = s.dict("screen")
        let rect = s.doubles("rect")
        #expect(s.bool("visible"))
        #expect(!s.bool("open"))
        #expect(rect[1] == 0, "hangs from the top edge")
        let centre = rect[0] + rect[2] / 2
        if screen.number("notchWidth") > 0 {
            // On a notch the island is the notch made wider: same height, centred on it.
            let notchCentre = screen.number("notchX") + screen.number("notchWidth") / 2
            #expect(abs(centre - notchCentre) <= 1)
            #expect(rect[3] == screen.number("notchHeight"))
            #expect(rect[2] > screen.number("notchWidth"))
            #expect(s.dict("theme").string("tint") == "#0E262B", "nobody has picked a theme: petrol")
        } else {
            #expect(abs(centre - screen.number("width") / 2) <= 1)
            #expect(rect[3] <= screen.number("menuBarHeight") + 1)
        }
        // The window is on that screen, at its very top.
        let w = s.doubles("window")
        #expect(abs(w[2] - rect[2]) < 0.5 && abs(w[3] - rect[3]) < 0.5)
    }

    @Test func theLicencesGoWithTheApp() throws {
        // MIT asks for its text and the names in every copy, so also in the built app.
        let inside = Condu.bundle.appendingPathComponent("Contents/Resources")
        for name in ["LICENSE", "THIRD-PARTY-NOTICES.md"] {
            let text = try String(contentsOf: inside.appendingPathComponent(name), encoding: .utf8)
            #expect(text == (try String(contentsOf: Condu.repo.appendingPathComponent(name), encoding: .utf8)))
            #expect(text.contains("shall be included in all"), "\(name) holds the licence's own words")
        }
        let notices = try String(contentsOf: inside.appendingPathComponent("THIRD-PARTY-NOTICES.md"), encoding: .utf8)
        for line in ["Copyright (c) 2026 Rover1218", "Copyright (c) 2023 LobeHub"] { #expect(notices.contains(line)) }
        #expect(notices.components(separatedBy: "Permission is hereby granted").count == 3, "each with its licence")
    }

    @Test func pointerOpensItAndLeavingClosesIt() throws {
        let app = try Condu(config: "[island]\nhover_delay_ms = 60\ncollapse_delay_ms = 120\n")
        try app.send("hover", ["inside": true])
        #expect(try app.wait { $0.bool("open") && !$0.bool("animating") })
        let open = try app.state()
        #expect(open.doubles("rect")[2] >= 520)
        #expect(open.doubles("rect")[3] > 200)
        #expect(open.strings("hits").contains("tab:notes"))
        try app.send("hover", ["inside": false])
        #expect(try app.wait { !$0.bool("open") && !$0.bool("animating") })
        #expect(try app.state().doubles("rect")[3] < 60)
    }

    @Test func itIsDrawnIntoASurfaceOfItsOwnAsLargeAsItsWindow() throws {
        let app = try Condu()
        func fits(_ s: [String: Any]) -> Bool {
            let window = s.doubles("window"), scale = (s["screen"] as? [String: Any])?["scale"] as? Double ?? 0
            return s.doubles("surface") == [(window[2] * scale).rounded(), (window[3] * scale).rounded()]
        }
        let closed = try app.state()
        #expect(fits(closed), "not AppKit's own way of drawing, which would show no surface")
        let open = try app.open("notes")
        #expect(fits(open) && open.doubles("surface")[1] > closed.doubles("surface")[1])
        // Closed again, the large surfaces are gone.
        #expect(try app.send("close").doubles("surface") == closed.doubles("surface"))
    }

    @Test func whileItOpensTheTabIsNotDrawnInEveryFrame() throws {
        let app = try Condu(config: "[island]\nhover_delay_ms = 60\n")
        try app.open("notes")
        try app.send("close")
        let before = try app.state()["keptFrames"] as? Int ?? -1
        try app.send("hover", ["inside": true])
        // (Nothing is asked meanwhile: asking draws.)
        Thread.sleep(forTimeInterval: 1.2)
        let after = try app.state()
        #expect(after.bool("open") && !after.bool("animating") && after["tab"] as? String == "notes")
        #expect((after["keptFrames"] as? Int ?? -1) - before >= 10, "most frames of the opening showed the picture made in the first")
        #expect(after.strings("hits").contains("tab:notes") && after.strings("fields").isEmpty == false, "and at its size it is the tab itself")
    }

    @Test func closedWhileAListGlidesItDrawsNoMore() throws {
        // With idle = "hidden" nothing is drawn once it is closed, and nothing must go on asking for frames.
        let app = try Condu(config: "[island]\nidle = \"hidden\"\n")
        let apps: [[String: Any]] = (1...30).map {
            ["path": "/Applications/App \($0).app/Contents/MacOS/App", "cpuMs": $0, "memoryMB": $0]
        }
        try app.send("service", ["processes": ["apps": apps]])
        try app.open("taskmgr")
        #expect(try app.waitPanel("taskmgr") { $0["rows"] as? Int == 30 })
        try app.send("scroll", ["dy": -400.0])
        #expect(try app.state().bool("ticking"), "the list glides")
        try app.send("close")
        #expect(try app.wait(2) { !$0.bool("ticking") })
    }

    @Test func aShortVisitDoesNotOpenIt() throws {
        let app = try Condu(config: "[island]\nhover_delay_ms = 600\n")
        try app.send("hover", ["inside": true])
        usleep(150_000)
        try app.send("hover", ["inside": false])
        usleep(700_000)
        #expect(!(try app.state().bool("open")))
    }

    @Test func everyTabOpensAndDrawsSomething() throws {
        let app = try Condu()
        let tabs = try app.state().strings("tabs")
        #expect(tabs.count == 15)
        for tab in tabs {
            let s = try app.open(tab)
            #expect(s.string("tab") == tab)
            #expect(s.bool("open"))
            #expect(pictureHasContent(try app.shot()), "\(tab) drew nothing")
        }
        // And by clicking the tab row, as a person would.
        let s = try app.click("tab:notes")
        #expect(s.string("tab") == "notes")
    }

    @Test func theLastTabIsRememberedOverARestart() throws {
        let app = try Condu()
        try app.open("todo")
        try app.send("close")
        try app.restart()
        try app.send("hover", ["inside": true])
        #expect(try app.wait { $0.bool("open") })
        #expect(try app.state().string("tab") == "todo")
    }

    @Test func editingConfigTomlTakesEffectAtOnce() throws {
        let app = try Condu(config: "theme = \"black\"\n")
        #expect(try app.state().dict("theme").string("tint") == "#000000")
        try app.writeConfig("theme = \"light\"\npanels = [\"notes\", \"todo\"]\n[island]\nexpanded_w = 640\n")
        #expect(try app.wait { $0.strings("tabs") == ["notes", "todo"] })
        let s = try app.open("notes")
        #expect(s.doubles("rect")[2] >= 640)
        #expect(s.dict("theme").string("tint") != "#000000")
        // A tab that is switched off can't be opened.
        #expect(try app.ask("open", ["tab": "music"])["ok"] as? Bool == false)
        // The open one is switched off: the tab that takes its place is opened, so it measures.
        try app.writeConfig("panels = [\"taskmgr\"]\n")
        #expect(try app.wait { $0.string("tab") == "taskmgr" })
        #expect(try app.panel("taskmgr").bool("measuring"))
    }

    @Test func aBrokenConfigIsReportedAndTheRestStillApplies() throws {
        let app = try Condu(config: "theme = \"ocean\"\nnonsense = 3\n[island]\nexpanded_w = 99999\n")
        let c = try app.send("config")
        let problems = c.strings("problems")
        #expect(problems.contains { $0.contains("nonsense") })
        #expect(problems.contains { $0.contains("expanded_w") })
        #expect(c.dict("values").string("theme") == "ocean")
        // The most a config may ask for, or what the screen has room for.
        let s = try app.open("notes")
        #expect(s.doubles("rect")[2] == min(1200, s.dict("screen").number("width") - 16))
    }

    @Test func aMissingQuoteChangesNothingAndIsNotWrittenOver() throws {
        let app = try Condu(config: "theme = \"black\"\npanels = [\"notes\", \"todo\"]\n")
        let broken = "theme = \"black\npanels = [\"notes\"]\n"
        try app.writeConfig(broken)
        #expect(try app.ask("setting", ["id": "theme", "value": "forest"])["written"] as? Bool != true)
        #expect(try app.readConfig() == broken)
        #expect(try app.send("config").strings("problems").count == 1)
        let s = try app.state()
        #expect(s.strings("tabs") == ["notes", "todo"] && s.dict("theme").string("tint") == "#000000")
        try app.writeConfig("theme = \"black\"\npanels = [\"notes\"]\n")
        #expect(try app.wait { $0.strings("tabs") == ["notes"] })
    }

    @Test func settingsWriteOneKeyAndKeepTheComments() throws {
        let text = "# my own notes about this file\ntheme = \"black\"  # dark, please\n\n[island]\n# how wide\nexpanded_w = 600\n"
        let app = try Condu(config: text)
        #expect(try app.send("setting", ["id": "theme", "value": "forest"]).bool("written"))
        #expect(try app.wait { $0.dict("theme").string("tint") != "#000000" })
        let after = try app.readConfig()
        #expect(after.contains("# my own notes about this file"))
        #expect(after.contains("theme = \"forest\"  # dark, please"))
        #expect(after.contains("# how wide\nexpanded_w = 600"))
        // A value the config would refuse is not written.
        #expect(try app.ask("setting", ["id": "theme", "value": "no-such-theme"])["written"] as? Bool != true)
        #expect(try app.readConfig() == after)
    }

    @Test func aKeyIsPressedInSettingsAndAllGoesBackWhileTheNotesStay() throws {
        let app = try Condu(config: "theme = \"rose\"\n[clipboard]\nmax_items = 900\n")
        let field = try #require(try app.open("notes").strings("fields").first { $0.hasPrefix("note.") })
        try app.type(field, "Paint for the fence")
        try app.send("close")
        func values() throws -> [String: Any] { try app.send("config").dict("values") }
        try app.send("settings", ["page": "keys", "button": "search.hotkey.change"])
        // ⌘K belongs to the apps: it goes on waiting. Then ⌃⌥K.
        try app.send("settings", ["page": "keys", "key": [40, 1 << 20]])
        #expect(try values().string("search.hotkey") == "alt+space")
        try app.send("settings", ["page": "keys", "key": [40, 1 << 18 | 1 << 19]])
        #expect(try values().string("search.hotkey") == "ctrl+alt+k")
        try app.send("settings", ["page": "keys", "button": "action.guide"])
        #expect(try app.opened() == ["https://github.com/enesonmez/condu/blob/main/docs/GUIDE.md"])
        let before = try app.readConfig()
        try app.send("settings", ["page": "about", "button": "action.defaults"])
        #expect(try app.readConfig() == before)
        try app.send("settings", ["page": "about", "button": "defaults.yes"])
        let now = try values()
        #expect(now.string("theme") == "petrol" && now.string("search.hotkey") == "alt+space" && now["clipboard.max_items"] as? Double == 900)
        #expect(try String(contentsOf: app.data.appendingPathComponent("config before.toml"), encoding: .utf8) == before)
        try app.restart()
        #expect(try values().string("theme") == "petrol" && app.panel("notes")["count"] as? Int == 1)
    }

    @Test func theSettingsWindowOpensOnEveryPage() throws {
        let app = try Condu()
        for page in SettingsModel.pages() {
            #expect(try app.send("settings", ["open": true, "page": page.id]).bool("visible"), "\(page.id)")
        }
        // "Tabs" has no page of its own: it opens the tab whose settings were looked at last.
        try app.send("settings", ["open": true, "page": "tools"])
        try app.send("settings", ["open": true, "page": "general"])
        #expect(try app.send("settings", ["open": true, "page": "tabs"]).string("page") == "tools")
        #expect(!(try app.send("settings", ["open": false]).bool("visible")))
    }

    @Test func aSizeSetInSettingsIsTheIslandsAtOnce() throws {
        let app = try Condu(config: "[island]\nshape = \"floating\"\nidle = \"pill\"\n")
        func set(_ id: String, _ value: Double) throws -> [Double] {
            let s = try app.send("setting", ["id": id, "value": value])
            #expect(s.bool("written"), "\(id)")
            return s.doubles("rect")
        }
        let before = try app.state().doubles("rect")
        #expect(try set("island.collapsed_w", 320)[2] == 320)
        #expect(try set("island.collapsed_h", 50)[3] == 50)
        #expect(try set("island.top_offset", 28)[1] == before[1] + 20)
        #expect(try app.readConfig().contains("collapsed_w = 320\ncollapsed_h = 50\ntop_offset = 28"))
        // Farther than the file goes is not written.
        #expect(try app.ask("setting", ["id": "island.collapsed_w", "value": 601.0])["written"] as? Bool != true)
    }

    @Test func anAssistantSwitchedOffInSettingsLeavesTheTab() throws {
        let app = try Condu()
        try app.send("setting", ["id": "assistant.claude", "value": false])
        let tiles = try app.panel("ai").strings("tiles")
        #expect(tiles.count == AILinks.all.count - 1 && !tiles.contains("Claude"))
    }

    /// On macOS 13 and later no program can look up what macOS starts for another, so the app gives what it kept to
    /// itself: were it told to macOS instead, the list would be empty.
    @Test func startingAtLoginInTheFileIsTakenButTheTestsConduTellsMacOSNothing() throws {
        let agent = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/dev.condu.mac.plist")
        let before = try? Data(contentsOf: agent)
        let app = try Condu(config: "theme = \"black\"\n")
        func on() throws -> Bool { try app.send("config").dict("values").bool("general.start_at_login") }
        try app.writeConfig("theme = \"light\"\n[general]\nstart_at_login = true\n")
        #expect(try app.wait { $0.dict("theme").string("tint") != "#000000" })
        #expect(try on() && app.readConfig().contains("start_at_login = true"))
        #expect(try app.send("setting", ["id": "general.start_at_login", "value": false]).bool("written"))
        #expect(try !on() && (try? Data(contentsOf: agent)) == before)
        #expect(try app.state()["loginUntold"] as? [Bool] == [true, false])
    }

    @Test func manageCalendarsSaysSoWhenTheirTabIsSwitchedOff() throws {
        let app = try Condu(config: "panels = [\"notes\"]\n")
        #expect(!(try app.send("service", ["settingsAction": "calendars"]).bool("open")))
        #expect(try app.state().dict("popup").string("title") == "The Calendar tab is switched off")
    }

    @Test func theSettingsSayWhichPermissionIsMissingAndLeadToIt() throws {
        let app = try Condu()
        try app.send("service", ["controls": ["trusted": false, "bluetoothPermission": "unasked"]])
        func needs(_ page: String, press: String? = nil) throws -> [String: Any] {
            var say: [String: Any] = ["open": true, "page": page]
            if let p = press { say["press"] = p }
            return try app.send("settings", say).dict("needs")
        }
        var popups = try needs("popups")
        #expect(popups.dict("popups.caps_lock").string("button") == "Open System Settings…")
        #expect(popups["popups.volume"] == nil)
        // The button opens the page; nothing is asked by looking.
        _ = try needs("popups", press: "popups.caps_lock")
        #expect(try app.opened() == ["x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"])
        // Given meanwhile: the line changes and the keys work at once.
        try app.send("service", ["controls": ["trusted": true]])
        popups = try needs("popups")
        #expect(popups.dict("popups.caps_lock").string("text") == "\(Need.accessibility.title) is allowed")
        var said = try app.send("service", ["controls": [:] as [String: Any]])
        #expect(said.bool("keys") && said["bluetoothQuestions"] as? Int == 0)
        // Taken back while the keys are listened to: they are let go at once, and the line says what is missing.
        said = try app.send("service", ["controls": ["losesTrust": true]])
        #expect(!said.bool("keys") && !said.strings("listening").contains("keys"))
        #expect(try needs("popups").dict("popups.caps_lock").string("button") == "Open System Settings…")
        try app.send("service", ["controls": ["trusted": true]])
        _ = try needs("popups")
        // One nobody has answered yet: macOS' question, from the list it belongs to.
        #expect(try needs("permissions").dict("permission.bluetooth").string("button") == "Allow…")
        _ = try needs("permissions", press: "permission.bluetooth")
        said = try app.send("service", ["controls": [:] as [String: Any]])
        #expect((said["bluetoothQuestions"] as? Int ?? 0) > 0)
        #expect(try app.panel("controls").string("detail") == "bluetooth")
        try app.send("settings", ["open": false])
    }

    @Test func aPopupShowsAndGoesAway() throws {
        let app = try Condu()
        let closed = try app.state().doubles("rect")
        let s = try app.send("popup", ["kind": "message", "title": "Stand-up", "body": "in 5 minutes"])
        #expect(s.dict("popup").string("title") == "Stand-up")
        #expect(s.doubles("rect")[3] > closed[3])
        #expect(pictureHasContent(try app.shot()))
        // Popups time out by the clock, which the test moves.
        try app.send("clock", ["advance": 30.0])
        #expect(try app.wait { $0["popup"] == nil })
        #expect(try app.state().doubles("rect")[3] == closed[3])
    }

    @Test func itHidesForAFullscreenAppAndComesBack() throws {
        let app = try Condu()
        #expect(!(try app.send("fullscreen", ["on": true]).bool("visible")))
        #expect(try app.send("fullscreen", ["on": false]).bool("visible"))
    }

    @Test func theClosedIslandMakesRoomForTheMenuBarAndTakesItBack() throws {
        let app = try Condu()
        let clock = try app.state()
        #expect(clock.string("size") == "idle")
        let r = clock.doubles("rect")
        // The Apple menu is far from it; an app's last menu reaching under its left edge is not.
        let apple: [Double] = [0, 0, 30, 24], menu = [r[0] - 20, 0, 40, 24]
        #expect(try app.send("menubar", ["taken": [apple]]).string("size") == "idle")
        let made = try app.send("menubar", ["taken": [apple, menu]])
        #expect(made.string("size") == "slim")
        #expect(made.doubles("rect")[0] >= menu[0] + menu[2], "it no longer covers the menu")
        #expect(try app.send("menubar", ["taken": [apple]]).string("size") == "idle")
        // An icon that comes while the same app stays in front: macOS says that the bar moved.
        #expect(try app.send("menubar", ["taken": [apple, menu], "told": true]).string("size") == "idle", "not looked yet")
        #expect(try app.wait { $0.string("size") == "slim" })
        try app.send("menubar", ["taken": [apple], "told": true])
        #expect(try app.wait { $0.string("size") == "idle" })
    }

    @Test func whereTheIconsCantBeSeenTheIslandRestsAsTheThinLineUnlessTheClockWasChosen() throws {
        let app = try Condu()
        #expect(try app.send("menubar", ["taken": [], "sees": false]).string("size") == "slim")
        #expect(try app.send("menubar", ["taken": [], "sees": true]).string("size") == "idle", "the permission was given")
        try app.send("menubar", ["taken": [], "sees": false])
        try app.writeConfig("[island]\nidle = \"clock\"\n")
        #expect(try app.wait { $0.string("size") == "idle" })
        try app.writeConfig("[island]\nshape = \"floating\"\n")
        #expect(try app.wait { $0.string("size") == "idle" && $0.doubles("rect")[1] > 0 }, "below the menu bar nothing is covered")
    }

    @Test func aReminderWaitsForWhatHidesTheIslandToEnd() throws {
        let app = try Condu()
        func ring(_ title: String) throws { try app.send("popup", ["title": title, "wait": true]) }
        try app.send("fullscreen", ["on": true])
        try ring("Stand-up")
        #expect(try app.state()["popup"] == nil)
        #expect(try app.send("fullscreen", ["on": false]).dict("popup").string("title") == "Stand-up")
        // The setting that hides it, switched off while the app still has the screen to itself.
        try app.send("clock", ["advance": 30.0])
        try app.send("fullscreen", ["on": true])
        try ring("Call mum")
        try app.writeConfig("[island]\nhide_in_fullscreen = false\n")
        #expect(try app.wait { $0.dict("popup").string("title") == "Call mum" })
    }

    @Test func aReminderWaitsUntilTheMacIsUnlocked() throws {
        let app = try Condu()
        try app.send("popup", ["title": "Stand-up", "wait": true])
        // Locked while it shows: nobody sees it, so it goes and comes back.
        try app.send("lock", ["on": true])
        #expect(try app.wait(2) { $0["popup"] == nil })
        try app.send("popup", ["title": "Call mum", "wait": true])
        try app.send("popup", ["kind": "level", "title": "Volume"])
        #expect(try app.state()["popup"] == nil)
        try app.send("lock", ["on": false])
        #expect(try app.wait(2) { $0.dict("popup").string("title") == "Stand-up" })
        try app.send("clock", ["advance": 30.0])
        #expect(try app.state().dict("popup").string("title") == "Call mum")
    }

    @Test func pausingHidesItUntilShownAgain() throws {
        let app = try Condu()
        #expect(!(try app.send("pause", ["on": true]).bool("visible")))
        #expect(try app.send("pause", ["on": false]).bool("visible"))
    }

    @Test func itSpeaksTheLanguageSetInConfig() throws {
        let app = try Condu(config: "panels = [\"notes\"]\n[general]\nlanguage = \"tr\"\n")
        #expect(try app.state().string("language") == "tr")
        try app.send("service", ["settingsAction": "calendars"])
        #expect(try app.state().dict("popup").string("title") == "Takvim sekmesi kapalı")
        try app.writeConfig("[general]\nlanguage = \"de\"\n")
        #expect(try app.wait { $0.string("language") == "de" })
    }

    @Test func onlyItsOwnFilesAppearInTheDataFolder() throws {
        let app = try Condu()
        try app.open("notes")
        try app.send("close")
        let allowed: Set<String> = ["config.toml", "s", "state.json", "shot.png"]
        for f in app.dataFiles() { #expect(allowed.contains(f), "unexpected file \(f)") }
        // The door the tests come in by is open to this user only, and what is made after it has the usual rights.
        func mode(_ path: String) throws -> Int? {
            try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
        }
        #expect(try mode(app.socket) == 0o600)
        #expect(try mode(app.data.appendingPathComponent("state.json").path) != 0o600)
    }

    @Test func aSecondStartWithUnknownArgumentsSaysSoAndQuits() throws {
        let p = Process()
        p.executableURL = Condu.binary
        p.arguments = ["--definitely-not-an-option"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        #expect(p.terminationStatus == 2)

        let v = Process()
        let pipe = Pipe()
        v.executableURL = Condu.binary
        v.arguments = ["--version"]
        v.standardOutput = pipe
        try v.run()
        v.waitUntilExit()
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        #expect(out.hasPrefix("Condu "))
    }

    /// There what is sealed would open with the real key, for whoever holds the socket.
    @Test func testModeIsRefusedOnTheUsualDataFolder() throws {
        // A home of the test's own, so that a Condu that does start touches nothing of the user's.
        let home = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("ce-home-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: home) }
        let usual = home.appendingPathComponent("Library/Application Support/Condu")
        for folder in [[], ["--data-dir", usual.path]] {
            let p = Process()
            p.executableURL = Condu.binary
            p.arguments = folder + ["--e2e", home.appendingPathComponent("s").path]
            p.environment = ProcessInfo.processInfo.environment.merging(["CFFIXED_USER_HOME": home.path]) { $1 }
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try p.run()
            let deadline = Date().addingTimeInterval(5)
            while p.isRunning, Date() < deadline { usleep(20_000) }
            let went = !p.isRunning
            if !went { p.terminate() }
            p.waitUntilExit()
            #expect(went && p.terminationStatus == 2, "\(folder)")
            #expect(!FileManager.default.fileExists(atPath: usual.appendingPathComponent("config.toml").path))
        }
    }
}
