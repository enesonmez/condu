// Music, Quick Controls and the popups that come from the Mac, in the real
// app. No player is asked or told anything and no switch of this Mac is
// read or touched: in `--e2e` mode the app talks to scripted players and a
// scripted Mac, and the test says what they answer.

import AppKit
import Foundation
import Testing

@Suite(.serialized) struct MusicControlsE2E {
    static let song: [String: Any] = ["title": "Paper Boats", "artist": "The Lanterns", "album": "Low Tide", "durationMs": 214_000, "positionMs": 61_000,
                                      "playing": true, "volume": 70]
    static let notice: [String: Any] = ["player": "music", "Player State": "Playing", "Name": "Paper Boats", "Artist": "The Lanterns", "Album": "Low Tide",
                                        "Total Time": 214_000]

    @Test func whatPlaysShowsInTheClosedIslandAndMacOSAsksOnlyAfterTheButton() throws {
        let app = try Condu(files: ["music.json": "{\"allowed\":[\"music\"],\"asked\":true}"])
        #expect(!app.dataFiles().contains("music.json"), "what an earlier Condu remembered is cleared away")
        try app.send("service", ["music": ["running": ["music"], "music": Self.song, "unasked": ["music"]]])
        // The player's own notice needs no question: the closed island shows that something plays.
        var said = try app.send("service", ["music": ["say": Self.notice]])
        #expect(said.strings("asked").isEmpty, "nothing was asked of the player")
        var m = try app.panel("music")
        #expect(m.bool("playing") && m.string("title") == "Paper Boats" && m["waiting"] as? Int == 1)
        // (Wider, with room for the title, when `music_title` is on; the plain pill otherwise.)
        #expect(["music", "collapsed"].contains(try app.state().string("size")))
        #expect(pictureHasContent(try app.shot()))
        // Opening the tab asks nothing yet; the button in it does.
        try app.open("music")
        #expect(pictureHasContent(try app.shot()))
        // (The players' turn comes once the island has opened.)
        usleep(700_000)
        said = try app.send("service", ["music": [:] as [String: Any]])
        #expect(said.strings("asked").isEmpty && said.strings("requested").isEmpty)
        try app.click("music.ask:music")
        #expect(try app.waitPanel("music") { $0["waiting"] as? Int == 0 })
        said = try app.send("service", ["music": [:] as [String: Any]])
        #expect(said.strings("asked") == ["music"] && said.strings("requested") == ["music"] && said["surprises"] as? Int == 0)
        m = try app.panel("music")
        #expect(m["volume"] as? Int == 70 && m["every"] as? Double == 0.5)
        #expect(pictureHasContent(try app.shot()))
        // The buttons are said to the player, and show at once.
        try app.click("music.play")
        #expect(try app.panel("music").bool("playing") == false)
        try app.click("music.play")
        try app.click("music.next")
        try app.click("music.seek", fraction: 0.5)
        said = try app.send("service", ["music": [:] as [String: Any]])
        #expect(said.strings("sent") == ["music playPause", "music playPause", "music next", "music seek 107"])
        let pos = (try app.panel("music")["positionMs"] as? NSNumber)?.intValue ?? 0
        #expect(abs(pos - 107_000) < 2500)
        // Another song shows by itself after "next", also when the player's notice never comes.
        try app.click("music.next")
        try app.send("service", ["music": ["music": Self.song.merging(["title": "Low Tide", "positionMs": 107_000]) { _, b in b }]])
        #expect(try app.waitPanel("music") { $0.string("title") == "Low Tide" })
        // The time moves on by itself; closed, nothing ticks.
        try app.send("clock", ["advance": 20.0])
        #expect(abs(((try app.panel("music")["positionMs"] as? NSNumber)?.intValue ?? 0) - 127_000) < 2500)
        try app.send("close")
        #expect(try app.panel("music")["every"] as? Double == 3)
        // With room for the title, which is there, and another one looks different.
        try app.writeConfig("[island]\nmusic_title = true\n")
        #expect(try app.wait { $0.string("size") == "music" })
        #expect(pictureHasContent(try app.shot()))
        try app.writeConfig("")
        #expect(try app.wait { $0.string("size") == "collapsed" })
        // The player stops: the closed island goes back to the clock.
        try app.send("service", ["music": ["say": ["player": "music", "Player State": "Stopped"]]])
        #expect(try app.panel("music").bool("playing") == false)
        #expect(try app.wait { $0.string("size") == "idle" })
        // Nothing about the players or the song is kept.
        app.stop()
        #expect(!app.dataFiles().contains("music.json"))
    }

    /// How tall the three bars are on the screen now; none when they are not there.
    private func bars(_ app: Condu) throws -> (moving: Bool, heights: [Double]) {
        let b = try app.state()["bars"] as? [String: Any] ?? [:]
        return (b.bool("moving"), (b["heights"] as? [NSNumber] ?? []).map(\.doubleValue))
    }

    @Test(.enabled(if: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, "Reduce motion is on: the bars stand still"))
    func theBarsGoOnMovingOnTheClosedIslandForAsLongAsTheSongDoes() throws {
        let app = try Condu()
        #expect(try !bars(app).moving)
        try app.send("service", ["music": ["running": ["music"], "music": Self.song]])
        try app.open("music")
        #expect(try app.wait { !$0.bool("animating") })
        #expect(try !bars(app).moving, "open, the tab shows the song itself")
        try app.send("close")
        #expect(try app.wait { !$0.bool("animating") })
        // Long after the island came to rest they still move.
        usleep(2_500_000)
        var seen: [[Double]] = []
        for _ in 0..<8 {
            let b = try bars(app)
            #expect(b.moving && b.heights.count == 3)
            seen.append(b.heights)
            usleep(110_000)
        }
        for i in 0..<3 {
            let one = seen.compactMap { $0.count == 3 ? $0[i] : nil }
            #expect((one.max() ?? 0) - (one.min() ?? 0) > 2, "bar \(i) moved: \(one)")
        }
        // The player pauses: they stop and go, and come back with the song.
        try app.send("service", ["music": ["say": Self.notice.merging(["Player State": "Paused"]) { _, b in b }]])
        #expect(try app.wait { ($0["bars"] as? [String: Any])?.bool("moving") == false })
        try app.send("service", ["music": ["say": Self.notice]])
        #expect(try app.wait { ($0["bars"] as? [String: Any])?.bool("moving") == true })
        // An island that is put away moves nothing.
        try app.send("pause")
        #expect(try app.wait { ($0["bars"] as? [String: Any])?.bool("moving") == false })
    }

    @Test func withoutTheAutomationPermissionTheMusicTabSaysHowToAllowIt() throws {
        let app = try Condu()
        try app.send("service", ["music": ["running": ["spotify"], "notAllowed": ["spotify"]]])
        try app.open("music")
        #expect(try app.panel("music")["refused"] as? Int == 1)
        #expect(pictureHasContent(try app.shot()))
        try app.click("music.allow")
        #expect(try app.opened() == ["x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"])
        // What the player's notice says still shows; a button that can't reach the player changes nothing.
        try app.send("service", ["music": ["say": ["player": "spotify", "Player State": "Playing", "Name": "July", "Artist": "Ada", "Duration": 180_000,
                                                   "Playback Position": 12.0]]])
        #expect(try app.panel("music").string("title") == "July")
        try app.click("music.play")
        #expect(try app.send("service", ["music": [:] as [String: Any]]).strings("sent").isEmpty)
        #expect(try app.panel("music").bool("playing"))
    }

    @Test func aPlayerThatDoesNotAnswerKeepsItsSong() throws {
        let app = try Condu()
        try app.send("service", ["music": ["running": ["music"], "music": Self.song]])
        try app.open("music")
        #expect(try app.panel("music").string("title") == "Paper Boats")
        try app.send("close")
        try app.send("service", ["music": ["noAnswer": ["music"]]])
        try app.open("music")
        try app.click("music.play")
        let m = try app.panel("music")
        #expect(m.string("title") == "Paper Boats" && m.bool("playing"), "nothing is forgotten, and nothing is shown as done")
        #expect(try app.send("service", ["music": [:] as [String: Any]]).strings("sent").isEmpty)
    }

    @Test func aSongThatPlaysAlreadyShowsInTheClosedIslandWithoutANotice() throws {
        // The tab starts listening when it is switched on, as it does when Condu starts.
        let app = try Condu(config: "panels = [\"notes\"]\n")
        try app.send("service", ["music": ["running": ["music"], "music": Self.song]])
        #expect(try app.state().string("size") == "idle")
        try app.writeConfig("panels = [\"notes\", \"music\"]\n")
        #expect(try app.wait { $0.string("size") == "collapsed" })
        #expect(try app.panel("music").string("title") == "Paper Boats")
        let said = try app.send("service", ["music": [:] as [String: Any]])
        #expect(said.strings("requested").isEmpty && said["surprises"] as? Int == 0)
    }

    @Test func spotifysCoverIsFetchedOnceForAnAlbumAndNotForAThinLine() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer { $0.host == "i.scdn.co" ? .bytes(stubPicture(300, 300, red: 0.3, green: 0.6, blue: 0.4)) : .notFound }
        let app = try Condu(config: "[island]\nmusic_line = true\n", env: ["CONDU_NET": stub.address])
        func plays(_ title: String) throws {
            let song = Self.song.merging(["title": title, "artAddress": "https://i.scdn.co/image/cover1"]) { _, b in b }
            try app.send("service", ["music": ["running": ["spotify"], "spotify": song,
                                               "say": ["player": "spotify", "Player State": "Playing", "Name": title, "Artist": "The Lanterns",
                                                       "Album": "Low Tide", "Duration": 214_000]]])
        }
        try plays("Paper Boats")
        usleep(500_000)
        #expect(stub.requests.isEmpty, "the closed island is a thin line")
        try app.writeConfig("")
        #expect(try app.waitPanel("music") { $0.bool("cover") })
        try plays("Low Tide")
        #expect(try app.waitPanel("music") { $0.string("title") == "Low Tide" && $0.bool("cover") })
        #expect(stub.requests.map(\.target) == ["/i.scdn.co/image/cover1"], "the second song has the same cover")
    }

    static let mac: [String: Any] = [
        "volume": 0.5, "wifiName": "Harbour Guest", "outputs": ["Speakers", "Headphones"],
        "networks": [["name": "Harbour Guest", "signal": -50], ["name": "Cafe", "signal": -70, "secured": false]],
        "devices": [["id": "aa-01", "name": "Headphones", "connected": false]], "battery": ["percent": 64, "pluggedIn": false],
    ]

    @Test func quickControlsReadTheMacWhileOpenAndSwitchWhatIsPressed() throws {
        let app = try Condu()
        try app.send("service", ["controls": Self.mac])
        #expect(try app.panel("controls").strings("watching").isEmpty, "closed, nothing listens")
        try app.open("controls")
        var c = try app.panel("controls")
        #expect(c.strings("watching") == ["audio", "wifi", "power"])
        #expect(c["volume"] as? Int == 50 && c["outputs"] as? Int == 2 && c["battery"] as? Int == 64)
        #expect(c.strings("on") == ["wifi", "mic"])
        #expect(pictureHasContent(try app.shot()))
        try app.click("ctl.volume", fraction: 0.8)
        try app.click("ctl.mute")
        try app.click("ctl.output:2")
        try app.click("ctl.tile:dark")
        try app.click("ctl.tile:mic")
        var said = try app.send("service", ["controls": [:] as [String: Any]])
        #expect(said.strings("did").filter { !$0.hasPrefix("volume") } == ["mute true", "output 2", "dark true", "mic true"])
        #expect(said.strings("did").contains { $0.hasPrefix("volume 8") })
        c = try app.panel("controls")
        #expect(c.bool("muted") && c.bool("dark") && c.bool("micMuted"))
        // A tile macOS has no public switch for opens its page of System Settings.
        try app.click("ctl.tile:focus")
        #expect(try app.opened() == ["x-apple.systempreferences:com.apple.preference.notifications?focus"])
        // The Wi-Fi list, and Bluetooth only once its list was opened.
        try app.open("controls")
        try app.click("ctl.tile:wifi")
        #expect(try app.waitPanel("controls") { $0["networks"] as? Int == 2 })
        #expect(pictureHasContent(try app.shot()))
        try app.click("ctl.back")
        said = try app.send("service", ["controls": [:] as [String: Any]])
        #expect(!said.strings("did").contains("devices"), "Bluetooth was not asked yet")
        try app.click("ctl.tile:bluetooth")
        #expect(try app.panel("controls")["devices"] as? Int == 1)
        try app.click("ctl.bt:aa-01")
        #expect(try app.waitPanel("controls") { $0["busy"] as? Int == 0 })
        said = try app.send("service", ["controls": [:] as [String: Any]])
        #expect(said.strings("did").contains("connect aa-01"))
        #expect(said.strings("listening").contains("bluetooth"), "from now on a device coming or going is said")
        #expect(said["bluetoothQuestions"] as? Int == 0)
        #expect(pictureHasContent(try app.shot()))
        try app.send("close")
        #expect(try app.panel("controls").strings("watching").isEmpty)
    }

    @Test func bluetoothIsLeftAloneWhileMacOSWouldHaveToAsk() throws {
        let app = try Condu(files: ["controls.json": "{\"bluetooth\":true}"])
        var said = try app.send("service", ["controls": Self.mac.merging(["follow": true]) { a, _ in a }])
        #expect(said.strings("listening").contains("bluetooth"))
        // macOS has forgotten the permission, as it does when Condu is rebuilt.
        said = try app.send("service", ["controls": ["bluetoothPermission": "unasked", "follow": true]])
        #expect(!said.strings("listening").contains("bluetooth"))
        try app.open("controls")
        #expect(try app.panel("controls").strings("watching") == ["audio", "wifi", "power"])
        said = try app.send("service", ["controls": [:] as [String: Any]])
        #expect(said["bluetoothQuestions"] as? Int == 0)
        // Its list asks, and fills by itself once that is answered.
        try app.click("ctl.tile:bluetooth")
        #expect(pictureHasContent(try app.shot()))
        said = try app.send("service", ["controls": ["bluetoothPermission": "allowed"]])
        #expect((said["bluetoothQuestions"] as? Int ?? 0) > 0)
        #expect(try app.waitPanel("controls") { $0["devices"] as? Int == 1 })
        #expect(try app.send("service", ["controls": [:] as [String: Any]]).strings("listening").contains("bluetooth"))
    }

    @Test func wifiAndBluetoothPopUpWithoutTheirNamesUntilMacOSTellsThem() throws {
        let app = try Condu(config: "[popups]\nwifi = true\nbluetooth_gone = true\n")
        func tell(_ what: [String: Any]) throws -> [String: Any] { try app.send("service", ["controls": what]) }
        var said = try tell(Self.mac.merging(["names": false, "bluetoothPermission": "unasked", "say": "wifi"]) { a, _ in a })
        #expect(said.strings("listening").contains("wireless") && !said.strings("listening").contains("bluetooth"))
        try app.send("clock", ["advance": 4.0])
        said = try tell(["wifiOn": false, "say": "wifi"])
        #expect(said.dict("popup").string("title") == "Wi-Fi" && said.dict("popup").string("body") == "Disconnected")
        said = try tell(["wifiOn": true, "say": "wifi"])
        #expect(said.dict("popup").string("title") == "Wi-Fi" && said.dict("popup").string("body") == "Connected")
        #expect(pictureHasContent(try app.shot()))
        said = try tell(["devices": [["id": "aa-01", "name": "Headphones", "connected": true]], "say": "wireless"])
        #expect(said.dict("popup").string("title") == "Bluetooth" && said.dict("popup").string("body") == "Connected")
        #expect(said["bluetoothQuestions"] as? Int == 0 && !said.strings("did").contains("devices"))
        // The button brings up macOS' question; once that was answered with no, the page of System Settings.
        try app.open("controls")
        try app.click("ctl.tile:wifi")
        try app.click("ctl.names")
        #expect(try tell([:]).strings("did").contains("ask for names"))
        _ = try tell(["namesRefused": true])
        try app.click("ctl.names")
        #expect(try app.opened() == ["x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"])
        try app.send("close")
        // Both are allowed: from now on by name.
        said = try tell(["names": true, "say": "wifi"])
        said = try tell(["wifiOn": false, "say": "wifi"])
        #expect(said.dict("popup").string("title") == "Harbour Guest")
        try app.open("controls")
        try app.click("ctl.tile:bluetooth")
        _ = try tell(["bluetoothPermission": "allowed"])
        #expect(try app.waitPanel("controls") { $0["devices"] as? Int == 1 })
        try app.send("close")
        said = try tell(["devices": [["id": "aa-01", "name": "Headphones", "connected": false]], "say": "bluetooth"])
        #expect(said.dict("popup").string("title") == "Headphones" && said.dict("popup").string("body") == "Disconnected")
    }

    @Test func anAppThatGoesFullScreenClosesTheOpenIslandAndAVolumeKeyShowsOnlyItsLevel() throws {
        let app = try Condu()
        let mac = Self.mac.merging(["volume": 0.5, "muted": false, "trusted": true, "follow": true]) { $1 }
        #expect(try app.send("service", ["controls": mac]).bool("keys"))
        try app.open("controls")
        #expect(!(try app.panel("controls").strings("watching").isEmpty))
        var s = try app.send("fullscreen", ["on": true])
        #expect(!s.bool("open") && !s.bool("visible"))
        #expect(try app.panel("controls").strings("watching").isEmpty, "the tab was told that it is closed")
        #expect(try app.send("service", ["controls": ["say": "key up"]]).dict("popup").string("body") == "56%")
        s = try app.send("finish")
        #expect(s.bool("visible") && s.string("size") == "level", "the level alone, not the tab")
        #expect(pictureHasContent(try app.shot()))
        #expect(!(try app.send("clock", ["advance": 4.0]).bool("visible")))
        s = try app.send("fullscreen", ["on": false])
        #expect(s.bool("visible") && !s.bool("open") && s.string("size") != "expanded")
    }

    @Test func theMacsOwnChangesPopUpAndTheVolumeKeysAreTakenOnlyWithThePermission() throws {
        let app = try Condu()
        var said = try app.send("service", ["controls": Self.mac.merging(["follow": true]) { a, _ in a }])
        #expect(said.strings("listening") == ["audio", "power", "wireless"], "by default nothing that needs a permission")
        #expect(said.bool("keys") == false)
        // The level changed elsewhere: it shows.
        said = try app.send("service", ["controls": ["volume": 0.75, "say": "volume"]])
        #expect(said.dict("popup").string("body") == "75%")
        #expect(pictureHasContent(try app.shot()))
        // Without the permission a volume key is macOS' own.
        said = try app.send("service", ["controls": ["say": "key up"]])
        #expect(said["took"] as? Bool == false)
        // With it, Condu answers the key itself.
        said = try app.send("service", ["controls": ["trusted": true, "follow": true]])
        #expect(said.bool("keys"))
        said = try app.send("service", ["controls": ["say": "key up"]])
        #expect(said["took"] as? Bool == true && said.dict("popup").string("body") == "81%")
        said = try app.send("service", ["controls": ["say": "key mute"]])
        #expect(said["took"] as? Bool == true && said.dict("popup").string("body") == "Muted")
        said = try app.send("service", ["controls": ["say": "caps on"]])
        #expect(said["took"] as? Bool == false && said.dict("popup").string("body") == "Caps Lock")
        // Over an app in full screen the key's level shows, alone and for a moment; nothing opens the island there.
        try app.send("clock", ["advance": 4.0])
        #expect(!(try app.send("fullscreen", ["on": true]).bool("visible")))
        try app.send("service", ["controls": ["volume": 0.5, "say": "volume"]])
        try app.send("service", ["controls": ["say": "caps on"]])
        #expect(!(try app.state().bool("visible")))
        said = try app.send("service", ["controls": ["muted": false, "say": "key up"]])
        #expect(said.dict("popup").string("body") == "56%")
        #expect(try app.state().bool("visible"))
        #expect(pictureHasContent(try app.shot()))
        try app.send("open", ["tab": "controls"])
        #expect(!(try app.state().bool("open")))
        try app.send("popup", ["title": "Stand-up", "wait": true])
        #expect(try app.state().dict("popup").string("title") == "Volume")
        #expect(!(try app.send("clock", ["advance": 4.0]).bool("visible")))
        #expect(try app.send("fullscreen", ["on": false]).dict("popup").string("title") == "Stand-up")
        // While the island is paused the keys are macOS'.
        try app.send("clock", ["advance": 30.0])
        try app.send("pause", ["on": true])
        said = try app.send("service", ["controls": ["say": "key up"]])
        #expect(said["took"] as? Bool == false && said["popup"] == nil)
        try app.send("pause", ["on": false])
        // The charger goes in (once the popup before it has gone). The first reading of the battery is no news.
        try app.send("clock", ["advance": 4.0])
        said = try app.send("service", ["controls": ["say": "power"]])
        #expect(said["popup"] == nil)
        said = try app.send("service", ["controls": ["battery": ["percent": 64, "pluggedIn": true], "say": "power"]])
        #expect(said.dict("popup").string("title") == "64%")
        // Switched off in config.toml: the keys are macOS' again and nothing is listened to.
        try app.writeConfig("[popups]\nvolume = false\nmic = false\npower = false\ncaps_lock = false\nbluetooth = false\n")
        #expect(try app.wait { _ in (try? app.send("service", ["controls": [:] as [String: Any]]).strings("listening").isEmpty) == true })
        said = try app.send("service", ["controls": ["say": "key up"]])
        #expect(said["took"] as? Bool == false)
    }
}
