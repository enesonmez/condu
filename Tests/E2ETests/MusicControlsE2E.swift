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

    @Test func whatPlaysShowsInTheClosedIslandAndAPlayerIsAskedOnlyOnceTheTabWasOpened() throws {
        let app = try Condu()
        try app.send("service", ["music": ["running": ["music"], "music": Self.song]])
        // The player's own notice needs no question: the closed island shows that something plays.
        var said = try app.send("service", ["music": ["say": Self.notice]])
        #expect(said.strings("asked").isEmpty, "nothing was asked of the player")
        var m = try app.panel("music")
        #expect(m.bool("playing") && m.string("title") == "Paper Boats" && !m.bool("asked"))
        // (Wider, with room for the title, when `music_title` is on; the plain pill otherwise.)
        #expect(["music", "collapsed"].contains(try app.state().string("size")))
        #expect(pictureHasContent(try app.shot()))
        // Opening the tab is the go-ahead.
        try app.open("music")
        said = try app.send("service", ["music": [:] as [String: Any]])
        #expect(said.strings("asked") == ["music"])
        m = try app.panel("music")
        #expect(m.bool("asked") && m["volume"] as? Int == 70 && m.bool("ticking"))
        #expect(app.dataFiles().contains("music.json"))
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
        // The time moves on by itself; closed, nothing ticks.
        try app.send("clock", ["advance": 20.0])
        #expect(abs(((try app.panel("music")["positionMs"] as? NSNumber)?.intValue ?? 0) - 127_000) < 2500)
        try app.send("close")
        #expect(try app.panel("music").bool("ticking") == false)
        // The player stops: the closed island goes back to the clock.
        try app.send("service", ["music": ["say": ["player": "music", "Player State": "Stopped"]]])
        #expect(try app.panel("music").bool("playing") == false)
        #expect(try app.wait { $0.string("size") == "idle" })
        // After a restart the go-ahead is remembered; nothing about the song is kept.
        try app.restart()
        #expect(try app.panel("music").bool("asked"))
        #expect(try String(contentsOf: app.data.appendingPathComponent("music.json"), encoding: .utf8).contains("Paper") == false)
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
        #expect(pictureHasContent(try app.shot()))
        try app.send("close")
        #expect(try app.panel("controls").strings("watching").isEmpty)
    }

    @Test func theMacsOwnChangesPopUpAndTheVolumeKeysAreTakenOnlyWithThePermission() throws {
        let app = try Condu()
        var said = try app.send("service", ["controls": Self.mac.merging(["follow": true]) { a, _ in a }])
        #expect(said.strings("listening") == ["audio", "power"], "by default nothing that needs a permission")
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
        // The charger goes in (once the popup before it has gone). The first reading of the battery is no news.
        try app.send("clock", ["advance": 4.0])
        said = try app.send("service", ["controls": ["say": "power"]])
        #expect(said["popup"] == nil)
        said = try app.send("service", ["controls": ["battery": ["percent": 64, "pluggedIn": true], "say": "power"]])
        #expect(said.dict("popup").string("title") == "64%")
        // Switched off in config.toml: the keys are macOS' again and nothing is listened to.
        try app.writeConfig("[popups]\nvolume = false\nmic = false\npower = false\ncaps_lock = false\n")
        #expect(try app.wait { _ in (try? app.send("service", ["controls": [:] as [String: Any]]).strings("listening").isEmpty) == true })
        said = try app.send("service", ["controls": ["say": "key up"]])
        #expect(said["took"] as? Bool == false)
    }
}
