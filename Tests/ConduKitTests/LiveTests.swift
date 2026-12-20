// Checks against the real thing, where a fake can't tell: the services on
// the internet as they answer today, and the Mac's own desktop.
//
// The internet ones run only when asked for by hand:
//     CONDU_LIVE_NET=1 make test
// They send what the app would send for a made-up user: the names "London"
// and "Qqzzxxyyvv", one well-known song, and a public holiday calendar.
// Putting a picture on the real desktop (and the user's own back) runs only
// with CONDU_LIVE_DESKTOP=1.

import AppKit
import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

/// Runs `body` on a thread that is not the main one, and waits for it.
private func offMain<T>(_ body: @escaping () -> T) -> T {
    var out: T?
    let done = DispatchSemaphore(value: 0)
    let t = Thread {
        out = body()
        done.signal()
    }
    t.start()
    done.wait()
    return out!
}

private let live = ProcessInfo.processInfo.environment["CONDU_LIVE_NET"] == "1"

@Suite struct NetAdapterTests {
    @Test func nothingButHttpsIsAskedAndNeverOnTheMainThread() {
        let net = URLNet()
        // (None of these leaves the Mac: they are refused before any request is made.)
        let refused = offMain { [net.bytes("http://example.com/", most: 1000), net.bytes("file:///etc/hosts", most: 1000), net.bytes("", most: 1000)] }
        #expect(refused.allSatisfy { $0 == nil })
        if Thread.isMainThread { #expect(net.bytes("https://example.com/", most: 1000) == nil) }
        #expect(NoNet().bytes("https://example.com/", most: 1000) == nil)
        // Under test, an address that can't be turned towards the stub is not asked at all.
        let stubbed = URLNet(stub: "http://example.com:80")
        #expect(offMain { stubbed.bytes("https://api.open-meteo.com/v1/forecast", most: 1000) } == nil)
    }

    @Test func lyricsAreAskedForOnceATrack() {
        let net = FakeNet()
        net.answers = { _ in Data(#"{"syncedLyrics":"[00:01]one\n[00:02]two"}"#.utf8) }
        let source = LyricsSource(net: net, work: Work.inline)
        let q = TrackQuery(title: "June", artist: "Ada", album: "Months", durationMs: 200_000)
        var got: [[LyricLine]] = []
        source.fetch(q) { got.append($0) }
        source.fetch(q) { got.append($0) }
        #expect(got.count == 2 && got[0] == got[1] && got[0].count == 2)
        #expect(net.asked.count == 1, "the second time it is known")
        #expect(net.hosts == ["lrclib.net"])
        // The player's notice and its own answer differ by a moment in how long the song is.
        source.fetch(TrackQuery(title: "June", artist: "Ada", album: "Months", durationMs: 199_999)) { got.append($0) }
        #expect(got.count == 3 && net.asked.count == 1, "still the same song")
        // One that wasn't found is asked for again another time.
        net.answers = { _ in nil }
        let other = TrackQuery(title: "July", artist: "Ada")
        source.fetch(other) { got.append($0) }
        source.fetch(other) { got.append($0) }
        #expect(got.last?.isEmpty == true)
        #expect(net.asked.count == 5)
    }

    @Test func theRealDesktopSaysWhatItShows() {
        guard !NSScreen.screens.isEmpty else { return }
        let desk = MacDesktop()
        let slots = desk.slots()
        #expect(slots.count == NSScreen.screens.count)
        #expect(Set(slots.map(\.screen)).count == slots.count, "each screen has a name of its own")
        #expect(desk.screenSize.w >= 640 && desk.screenSize.h >= 480)
        #expect(!desk.set(DeskSlot(screen: "no such screen", path: "/nowhere.jpg")), "nothing is put on a screen that isn't there")
    }
}

@Suite(.enabled(if: live, "set CONDU_LIVE_NET=1 to ask the real services")) struct LiveNet {
    @Test func theWeatherServiceAnswersAsExpected() {
        let net = URLNet()
        let london = offMain { Weather.lookUp("London") { net.json($0) } }
        let r = try? london.get()
        #expect(r?.place == "London")
        #expect(r?.country == "GB")
        #expect(r?.days.count == Weather.days + 1)
        let nowhere = offMain { Weather.lookUp("Qqzzxxyyvv") { net.json($0) } }
        if case .failure(let t) = nowhere { #expect(t == .noSuchPlace) } else { Issue.record("a place nobody knows was found") }
    }

    @Test func everyWallpaperSectionGivesPicturesThatCanBeCutToTheScreen() {
        let net = URLNet()
        let size = PixelSize(1470 * 2, 956 * 2)
        let day = WallClock.today().number
        for section in WallSection.allCases {
            let got = offMain { WallSources.fetch(section, day: day, size: size) { net.json($0) } } ?? []
            #expect(got.count >= 8, "\(section.rawValue): \(got.count) pictures")
            guard let first = got.first, let small = WallSources.address(first.id, size: size, small: true) else { continue }
            let card = offMain { net.bytes(small, most: 4 * 1024 * 1024) }
            #expect(card.map(WallSources.isPicture) == true, "\(section.rawValue): the card")
        }
        // One full picture from each service, cut to the screen.
        for section in [WallSection.today, .photos, .nature] {
            guard let first = offMain({ WallSources.fetch(section, day: day, size: size) { net.json($0) } })?.first,
                  let address = WallSources.address(first.id, size: size, small: false) else { continue }
            let full = offMain { net.bytes(address, most: WallSources.mostBytes) }
            #expect(full.map(WallSources.isPicture) == true, "\(section.rawValue): the picture")
            let cut = full.flatMap { PictureTools.cut($0, to: size) }
            let image = cut.flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
            #expect(image?.width == size.w && image?.height == size.h, "\(section.rawValue)")
        }
    }

    @Test func theLyricsServiceKnowsAWellKnownSong() {
        let net = URLNet()
        let q = TrackQuery(title: "Bohemian Rhapsody", artist: "Queen", album: "A Night at the Opera", durationMs: 354_000)
        let lines = offMain { Lyrics.lookUp(q) { net.json($0) } }
        #expect(lines.count > 20, "\(lines.count) lines")
    }

    @Test func aPublicCalendarReads() {
        let net = URLNet()
        let link = Feeds.normalLink("https://calendar.google.com/calendar/ical/en.usa%23holiday%40group.v.calendar.google.com/public/basic.ics")
        let data = offMain { link.flatMap { net.bytes($0, most: Feeds.mostBytes) } }
        let read = data.map { Feeds.read($0, today: WallClock.today(), local: ICS.local()) }
        let events = (try? read?.get())?.events ?? []
        #expect(!events.isEmpty)
        #expect(events.allSatisfy { $0.allDay && $0.end > $0.start })
        // The page itself is no calendar.
        let page = offMain { net.bytes("https://calendar.google.com/", most: Feeds.mostBytes) }
        if let page = page, case .success = Feeds.read(page, today: WallClock.today(), local: ICS.local()) {
            Issue.record("a web page was read as a calendar")
        }
    }
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["CONDU_LIVE_DESKTOP"] == "1", "set CONDU_LIVE_DESKTOP=1 to change the real desktop for a moment"))
struct LiveDesktop {
    /// Puts a picture on the real desktop and the user's own back, as the
    /// Wallpapers tab does. Only the Space in front is changed.
    @Test func aPictureGoesUpAndTheUsersOwnComesBack() throws {
        let desk = MacDesktop()
        let before = desk.slots()
        try #require(!before.isEmpty && before.allSatisfy { !$0.path.isEmpty }, "every screen shows a picture file")
        let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-live-\(UUID().uuidString.prefix(6)).jpg")
        try landscapeJPEG(desk.screenSize.w / 2, desk.screenSize.h / 2, hue: 200).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let wait = { RunLoop.current.run(until: Date().addingTimeInterval(WallDesk.settleStep)) }
        #expect(desk.setAll(file.path))
        // macOS reports the old picture for a moment after it took the new one.
        var looks = 0
        #expect(WallDesk.settled({ WallDesk.allShow($0, FileGate.resolved(file).path) }, now: { looks += 1; return desk.slots() }, pause: wait))
        print("the real desktop reported the new picture at look \(looks) (\(Int(Double(looks - 1) * WallDesk.settleStep * 1000)) ms)")
        for own in before { #expect(desk.set(own)) }
        #expect(WallDesk.settled({ $0.map(\.path) == before.map(\.path) }, now: { desk.slots() }, pause: wait))
    }
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["CONDU_LIVE_AUDIO"] == "1", "set CONDU_LIVE_AUDIO=1 to move the real volume a step and back"))
struct LiveAudio {
    /// Moves the real volume by a quarter of a key's step and puts it back,
    /// as a volume key would through Condu. Mute and the output in use are
    /// left alone.
    @Test func theRealVolumeFollowsAndComesBack() throws {
        let audio = MacAudio()
        let before = try #require(audio.volume, "this output has a level of its own")
        var heard = 0
        let token = audio.watch { change in if change == .volume { heard += 1 } }
        defer { audio.unwatch(token) }
        let up = before < 0.9
        let moved = ControlsLogic.stepped(before, up: up, fine: true)
        audio.setVolume(moved)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let now = try #require(audio.volume)
        #expect(abs(now - moved) < 0.02, "asked for \(moved), the Mac says \(now)")
        audio.setVolume(before)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        #expect(abs((audio.volume ?? -1) - before) < 0.02, "back where it was")
        print("the real volume moved from \(ControlsLogic.percent(before)) to \(ControlsLogic.percent(now)) and back; Core Audio said so \(heard) time(s)")
    }
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["CONDU_LIVE_SCREEN"] == "1", "set CONDU_LIVE_SCREEN=1 to take one tiny picture of the screen's corner"))
struct LiveScreen {
    /// Starts macOS' real screenshot tool through the real runner, for an 8 x 8
    /// point square at the top left corner of the screen, and looks at what
    /// it wrote. Without the Screen Recording permission such a picture shows
    /// only the desktop picture; it is looked at only as far as its size.
    @Test func theRealToolWritesAPicture() throws {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-live-shot-\(UUID().uuidString.prefix(6))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("corner.png")
        let ran = try #require(offMain { MacRunner().run(.screencapture, ["-x", "-R0,0,8,8", "-t", "png", file.path], in: folder, timeout: 20, stop: nil) })
        #expect(ran.worked, "the tool ended \(ran.end) with \(ran.status): \(ran.output)")
        let image = try #require(NSBitmapImageRep(data: try Data(contentsOf: file)), "the file is a picture")
        #expect(image.pixelsWide >= 8 && image.pixelsWide <= 32 && image.pixelsHigh >= 8 && image.pixelsHigh <= 32)
        print("the real tool wrote a \(image.pixelsWide) x \(image.pixelsHigh) pixel PNG of the screen's corner")
    }
}
