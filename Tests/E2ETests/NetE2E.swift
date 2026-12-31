// The features that ask the internet, in the real app: followed calendars,
// the weather, wallpapers, and the island's colours from the desktop's
// picture. The app's requests go to a stub server on this Mac (see
// StubServer.swift), and its desktop is only remembered: no test reaches the
// real internet or changes the user's wallpaper.

import AppKit
import ConduCore
import Foundation
import ImageIO
import Testing

/// A made-up picture in one main colour, as JPEG.
func stubPicture(_ w: Int, _ h: Int, red: Double, green: Double, blue: Double) -> Data {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let colors = [CGColor(srgbRed: red, green: green, blue: blue, alpha: 1), CGColor(srgbRed: red * 0.45, green: green * 0.45, blue: blue * 0.45, alpha: 1)]
    let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: w, y: h), options: [])
    // Something to see, so the file is not all one flat colour.
    for i in 0..<12 {
        ctx.setFillColor(CGColor(srgbRed: red, green: green, blue: blue, alpha: 0.35))
        ctx.fillEllipse(in: CGRect(x: Double(i * w) / 12, y: Double((i * 37) % h), width: Double(w) / 6, height: Double(h) / 4))
    }
    let data = NSMutableData()
    let dest = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
    CGImageDestinationFinalize(dest)
    return data as Data
}

private func pixelSize(_ url: URL) -> [Int] {
    guard let s = CGImageSourceCreateWithURL(url as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, nil) else { return [] }
    return [i.width, i.height]
}

/// "DTSTART:…" for a time on the wall of this Mac, `minutes` from now.
private func inMinutes(_ minutes: Int, length: Int = 30) -> String {
    func stamp(_ m: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd'T'HHmm'00'"
        return f.string(from: Date().addingTimeInterval(Double(m) * 60))
    }
    return "DTSTART:\(stamp(minutes))\r\nDTEND:\(stamp(minutes + length))"
}

private func calendarFile(_ name: String, _ events: [(String, String)]) -> String {
    var text = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nX-WR-CALNAME:\(name)\r\n"
    for (i, e) in events.enumerated() { text += "BEGIN:VEVENT\r\nUID:e\(i)\r\nSUMMARY:\(e.0)\r\n\(e.1)\r\nEND:VEVENT\r\n" }
    return text + "END:VCALENDAR\r\n"
}

@Suite(.serialized) struct NetE2E {
    static let link = "https://calendar.example.com/ical/private-s3cr3tt0ken/basic.ics"

    @Test func withoutAStubNothingIsAskedOfAnyoneAndTheTabsSaySo() throws {
        let app = try Condu(config: "[widgets]\nplace = \"Lisbon\"\n")
        try app.open("wallpapers")
        #expect(try app.waitPanel("wallpapers") { $0.string("trouble") == "The picture service didn't answer" })
        #expect(pictureHasContent(try app.shot()))
        try app.open("widgets")
        #expect(try app.waitPanel("widgets") { $0.dict("weather").string("trouble") == "offline" })
        #expect(pictureHasContent(try app.shot()))
    }

    @Test func aCalendarIsFollowedByItsLinkAndSaysWhenAnEventIsNear() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer { r in
            guard r.host == "calendar.example.com", r.path == "/ical/private-s3cr3tt0ken/basic.ics" else { return .notFound }
            var answer = StubServer.Response.text(calendarFile("Team", [("Stand-up", inMinutes(14)), ("Offsite", "DTSTART;VALUE=DATE:20991231")]),
                                                  type: "text/calendar")
            answer.headers["Set-Cookie"] = "session=abc; Path=/"
            return answer
        }
        let app = try Condu(env: ["CONDU_NET": stub.address])
        defer { app.board.releaseGlobally() }
        try app.open("calendar")
        #expect(stub.requests.isEmpty, "nothing is asked while no calendar is followed")
        try app.click("cal.manage")
        #expect(try app.panel("calendar").bool("managing"))
        #expect(pictureHasContent(try app.shot()))
        // Each service's settings page would be opened in the browser; here it is only written down.
        try app.click("cal.provider:1")
        try app.click("cal.openProvider")
        #expect(try app.opened() == ["https://outlook.live.com/calendar/0/options/calendar/SharedCalendars"])

        app.copy("webcal://calendar.example.com/ical/private-s3cr3tt0ken/basic.ics")
        try app.click("cal.paste")
        #expect(try app.waitPanel("calendar") { $0.string("check") == "found" })
        var c = try app.panel("calendar")
        #expect(c["calendars"] as? Int == 1)
        #expect(c["events"] as? Int == 1, "the one far in the future is outside what is kept")
        #expect(pictureHasContent(try app.shot()))
        // The link is kept sealed: the file has the calendar's name, not its link.
        let kept = try String(contentsOf: app.data.appendingPathComponent("calendars.json"), encoding: .utf8)
        #expect(kept.contains("Team") && !kept.contains("s3cr3t") && !kept.contains("calendar.example.com"))
        // The request named Condu, and carried nothing else of the user's.
        let first = try #require(stub.requests.first)
        #expect(first.headers["user-agent"]?.hasPrefix("Condu/") == true)
        #expect(first.headers["cookie"] == nil && first.headers["authorization"] == nil && first.headers["referer"] == nil)
        #expect(first.headers["accept-language"] == "en", "not the list of languages this Mac's user reads")

        // The event is on today (just before midnight it is on tomorrow), and the island says it ten minutes before.
        try app.click("cal.manage")
        c = try app.panel("calendar")
        let today = Calendar.current.isDateInToday(Date().addingTimeInterval(14 * 60))
        #expect(c["eventsOnPicked"] as? Int == (today ? 1 : 0))
        try app.send("close")
        #expect(try app.state()["popup"] == nil)
        let said = try app.send("clock", ["advance": 4.5 * 60])
        #expect(said.dict("popup").string("title") == "Stand-up")
        #expect(try app.opened().contains("sound Ping"))
        // And again when it starts.
        let begun = try app.send("clock", ["advance": 10 * 60.0])
        #expect(begun.dict("popup").string("title") == "Stand-up" && begun.dict("popup").string("body").hasPrefix("Started: "))

        // After a restart it is read again from the sealed link; no cookie comes back.
        stub.forget()
        try app.restart()
        #expect(try app.waitPanel("calendar") { $0["events"] as? Int == 1 })
        #expect(stub.requests.count == 1)
        #expect(stub.requests.first?.headers["cookie"] == nil, "what the server set is not kept")
        // Opening the tab reads it again, but not when that was just done.
        try app.open("calendar")
        #expect(stub.requests.count == 1)
        try app.send("close")
        try app.send("clock", ["advance": 6 * 60.0])
        try app.open("calendar")
        #expect(try app.wait { _ in stub.requests.count == 2 })
        // Removing it forgets the link.
        try app.click("cal.manage")
        try app.click("cal.remove:0")
        c = try app.panel("calendar")
        #expect(c["calendars"] as? Int == 0 && c["events"] as? Int == 0)
        #expect(try String(contentsOf: app.data.appendingPathComponent("calendars.json"), encoding: .utf8).contains("link") == false)
    }

    /// What a newly built Condu finds: macOS would ask before it may use the key.
    @Test func aLockedCalendarWaitsForTheButtonAndAsksNothingAtTheStart() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer { _ in .text(calendarFile("Team", [("Stand-up", inMinutes(14))]), type: "text/calendar") }
        let app = try Condu(env: ["CONDU_NET": stub.address])
        defer { app.board.releaseGlobally() }
        try app.open("calendar")
        try app.click("cal.manage")
        app.copy(NetE2E.link)
        try app.click("cal.paste")
        #expect(try app.waitPanel("calendar") { $0.string("check") == "found" })
        stub.forget()

        try app.restart(env: ["CONDU_SEAL": "locked"])
        try app.open("calendar")
        var c = try app.panel("calendar")
        #expect(c["waiting"] as? Int == 1 && c["calendars"] as? Int == 0 && c.string("lock") == "asks")
        #expect(pictureHasContent(try app.shot()))
        #expect(try app.send("service", ["seal": ["answer": false]])["asked"] as? Int == 0)
        #expect(stub.requests.isEmpty)
        // No, then yes.
        try app.click("cal.unlock")
        #expect(try app.waitPanel("calendar") { $0.string("lock") == "refused" })
        #expect(try String(contentsOf: app.data.appendingPathComponent("calendars.json"), encoding: .utf8).contains("Team"))
        try app.send("service", ["seal": ["answer": true]])
        try app.click("cal.unlock")
        #expect(try app.waitPanel("calendar") { $0["events"] as? Int == 1 })
        c = try app.panel("calendar")
        #expect(c["waiting"] as? Int == 0 && c["calendars"] as? Int == 1 && c.string("lock") == "open")
        #expect(try app.send("service", ["seal": [String: Any]()])["asked"] as? Int == 2)
        #expect(stub.requests.count == 1)
    }

    @Test func settingsLeadsToTheListOfCalendars() throws {
        let app = try Condu()
        #expect(try app.send("config").dict("values")["calendar.event_reminders"] as? Bool == true)
        let s = try app.send("service", ["settingsAction": "calendars"])
        #expect(s.bool("open") && s.string("tab") == "calendar")
        #expect(try app.panel("calendar").bool("managing"))
        #expect(try app.state().strings("hits").contains("cal.paste"))
        // The list stays up when the island closes and opens again: the link is fetched from the browser in between.
        try app.send("close")
        try app.open("calendar")
        #expect(try app.panel("calendar").bool("managing"))
        try app.click("cal.manage")
        #expect(try app.panel("calendar").bool("managing") == false)
    }

    @Test func whatIsNoCalendarIsRefusedAndNothingLeavesThisMac() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer { r in
            switch r.path {
            case "/page": return .text("<!DOCTYPE html><html>Sign in</html>", type: "text/html")
            case "/huge.ics":
                // Says it is twenty megabytes: refused before any of it is read.
                var big = StubServer.Response.text(calendarFile("Huge", []), type: "text/calendar")
                big.headers["Content-Length"] = "20000000"
                return big
            case "/endless.ics":
                // A calendar like any other, but too long, which it doesn't say: cut off while it is read.
                var long = StubServer.Response.text(calendarFile("Endless", [("Stand-up", inMinutes(14))]), type: "text/calendar")
                long.body.append(Data(repeating: 0x0A, count: Feeds.mostBytes))
                long.saysLength = false
                return long
            case "/private.ics":
                return StubServer.Response(status: 401, headers: ["WWW-Authenticate": "Basic realm=\"calendars\""], body: Data("no".utf8))
            case "/moved.ics": return StubServer.Response(status: 302, headers: ["Location": "https://elsewhere.example.org/a.ics"])
            case "/plain.ics": return StubServer.Response(status: 302, headers: ["Location": "http://elsewhere.example.org/a.ics"])
            default: return .notFound
            }
        }
        let app = try Condu(env: ["CONDU_NET": stub.address])
        defer { app.board.releaseGlobally() }
        try app.open("calendar")
        try app.click("cal.manage")
        for (text, want) in [("call mum at 6", "notALink"), ("http://calendar.example.com/a.ics", "notALink"),
                             ("https://calendar.example.com/page", "notCalendar"), ("https://calendar.example.com/gone.ics", "noAnswer"),
                             ("https://calendar.example.com/huge.ics", "noAnswer"),
                             ("https://calendar.example.com/endless.ics", "noAnswer"), ("https://calendar.example.com/private.ics", "noAnswer"),
                             ("https://calendar.example.com/moved.ics", "noAnswer"),
                             ("https://calendar.example.com/plain.ics", "noAnswer")] {
            app.copy(text)
            try app.click("cal.paste")
            #expect(try app.waitPanel("calendar") { $0.string("check") == want }, "\(text)")
        }
        #expect(pictureHasContent(try app.shot()))
        #expect(try app.panel("calendar")["calendars"] as? Int == 0)
        #expect(!FileManager.default.fileExists(atPath: app.data.appendingPathComponent("calendars.json").path))
        // Seven were asked for; every one of them here, at the host the link named, and none with a name and password.
        #expect(stub.requests.count == 7)
        #expect(stub.requests.allSatisfy { $0.headers["authorization"] == nil })
        #expect(Set(stub.requests.map(\.host)) == ["calendar.example.com"])
    }

    @Test func theWeatherIsAskedOnlyOnceAPlaceIsTyped() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer { r in
            if r.host == "geocoding-api.open-meteo.com" {
                return .text(#"{"results":[{"name":"Lisbon","country_code":"PT","latitude":38.72,"longitude":-9.13}]}"#)
            }
            if r.host == "api.open-meteo.com" {
                return .text("""
                {"current":{"temperature_2m":18.6,"apparent_temperature":17.2,"weather_code":2,"is_day":1},
                 "daily":{"time":["2026-12-07","2026-12-08","2026-12-09","2026-12-10"],"weather_code":[2,61,3,0],
                          "temperature_2m_max":[19.4,16.9,15.2,17.8],"temperature_2m_min":[12.1,11.7,9.4,10.2]}}
                """)
            }
            return .notFound
        }
        let app = try Condu(env: ["CONDU_NET": stub.address])
        try app.open("widgets")
        var w = try app.panel("widgets").dict("weather")
        #expect(!w.bool("place") && !w.bool("report"))
        #expect(stub.requests.isEmpty, "no place, no request")
        #expect(pictureHasContent(try app.shot()))
        try app.click("weather.edit")
        #expect(try app.state().strings("fields") == ["weather.place"])
        try app.type("weather.place", "Lisbon", commit: true)
        #expect(try app.waitPanel("widgets") { $0.dict("weather").bool("report") })
        w = try app.panel("widgets").dict("weather")
        #expect(w.string("now") == "19°C" && w["days"] as? Int == 4 && w.string("sky") == "partly")
        #expect(try app.readConfig().contains("place = \"Lisbon\""))
        #expect(stub.requests.map(\.host) == ["geocoding-api.open-meteo.com", "api.open-meteo.com"])
        #expect(stub.requests.first?.path.hasPrefix("/v1/search?name=Lisbon&") == true)
        #expect(stub.requests.last?.path.contains("latitude=38.72&longitude=-9.13") == true)
        #expect(pictureHasContent(try app.shot()))
        // A click on the temperature switches to °F, in config.toml too.
        try app.click("weather.unit")
        #expect(try app.waitPanel("widgets") { $0.dict("weather").string("now") == "65°F" })
        #expect(try app.readConfig().contains("unit = \"fahrenheit\""))
        // Closing and opening again asks nothing new.
        try app.send("close")
        try app.open("widgets")
        #expect(stub.requests.count == 2)
        // After a restart the place is known from the settings and asked for when the tab is opened.
        try app.restart()
        #expect(stub.requests.count == 2, "not before the tab is opened")
        try app.open("widgets")
        #expect(try app.waitPanel("widgets") { $0.dict("weather").bool("report") })
        #expect(stub.requests.count == 4)
    }

    static let ids = ["abcd11", "abcd22", "abcd33", "abcd44", "abcd55"]

    static func pictures(_ r: StubServer.Request) -> StubServer.Response {
        switch r.host {
        case "wallhaven.cc":
            let data = ids.map { #"{"id":"\#($0)","file_type":"image/jpeg","purity":"sfw"}"# }.joined(separator: ",")
            return .text(#"{"meta":{"last_page":40},"data":[\#(data)]}"#)
        case "th.wallhaven.cc": return .bytes(stubPicture(320, 180, red: 0.2, green: 0.5, blue: 0.9))
        case "w.wallhaven.cc": return .bytes(stubPicture(1200, 1200, red: 0.2, green: 0.5, blue: 0.9))
        case "www.bing.com":
            if r.path.hasPrefix("/HPImageArchive.aspx") { return .text(#"{"images":[{"urlbase":"/th?id=OHR.Dunes_EN-US1","title":"Dunes"}]}"#) }
            return .bytes(stubPicture(640, 360, red: 0.9, green: 0.6, blue: 0.2))
        default: return .notFound
        }
    }

    @Test func aPictureOfTheDaySwitchedOffWhileItIsOnItsWayDoesNotGoUp() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        let lock = NSLock()
        var sent = false
        stub.answer { r in
            let answer = NetE2E.pictures(r)
            guard r.host == "w.wallhaven.cc" else { return answer }
            // (Long enough for a change of mind.)
            Thread.sleep(forTimeInterval: 1)
            lock.lock()
            sent = true
            lock.unlock()
            return answer
        }
        let app = try Condu(config: "[wallpapers]\ndaily = true\nsection = \"calm\"\n", env: ["CONDU_NET": stub.address])
        #expect(try app.wait { _ in stub.requests.contains { $0.host == "w.wallhaven.cc" } })
        #expect(try app.send("setting", ["id": "wallpapers.daily", "value": false]).bool("written"))
        #expect(try app.wait { _ in
            lock.lock()
            defer { lock.unlock() }
            return sent
        })
        #expect(try app.waitPanel("wallpapers") { !$0.bool("dailyRunning") })
        #expect(try app.send("service", ["desktop": true]).strings("sets").isEmpty)
        // And wanted again, it does.
        #expect(try app.send("setting", ["id": "wallpapers.daily", "value": true]).bool("written"))
        #expect(try app.wait(10) { _ in try! app.send("service", ["desktop": true]).strings("sets").count == 1 })
    }

    @Test func wallpapersAreListedCutToTheScreenAndPutOnTheDesktop() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer(NetE2E.pictures)
        let app = try Condu(env: ["CONDU_NET": stub.address])
        #expect(stub.requests.isEmpty)
        #expect(!app.dataFiles().contains("wallpapers"), "nothing is fetched or kept before the tab is opened")
        try app.open("wallpapers")
        #expect(try app.waitPanel("wallpapers", 10) { $0["pictures"] as? Int == 5 && $0["cards"] as? Int == 5 && !$0.bool("looking") })
        var w = try app.panel("wallpapers")
        #expect(w.string("section") == "calm" && w.string("current") == "yours")
        #expect(Set(stub.requests.map(\.host)) == ["wallhaven.cc", "th.wallhaven.cc"])
        let search = try #require(stub.requests.first)
        #expect(search.path.contains("purity=100") && search.path.contains("atleast=640x360"), "safe pictures, as large as the screen")
        #expect(pictureHasContent(try app.shot()))

        // A click fetches the picture, cuts it to the screen and puts it up. As on a real
        // Mac, the desktop goes on reporting the old picture for a moment after it took the new one.
        let before = try app.send("service", ["desktop": true, "lag": 3])
        let own = try #require(before.strings("shown").first)
        stub.answer {
            var a = NetE2E.pictures($0)
            if $0.host == "w.wallhaven.cc" { a.lasts = 2 }
            return a
        }
        try app.click("wall.pick:wh-abcd33-jpg")
        #expect(try app.waitPanel("wallpapers", 10) { $0.bool("changing") && (1..<100).contains($0["got"] as? Int ?? 0) }, "how much of it is here")
        #expect(try app.waitPanel("wallpapers", 10) { $0.string("current") == "wh-abcd33-jpg" && !$0.bool("changing") })
        #expect(try app.panel("wallpapers")["got"] == nil)
        let file = app.data.appendingPathComponent("wallpapers/wh-abcd33-jpg_640x360.jpg")
        var desk = try app.send("service", ["desktop": true])
        #expect(desk.strings("sets") == [file.path])
        #expect(try app.panel("wallpapers")["trouble"] == nil, "a desktop that reports late did take the picture")
        #expect(pixelSize(file) == [640, 360])
        #expect(pictureHasContent(try app.shot()))
        // The user's own is remembered by its place, and one click away.
        let kept = try String(contentsOf: app.data.appendingPathComponent("wallpapers/kept.json"), encoding: .utf8)
        #expect(kept.contains("Example.heic"))
        try app.click("wall.pick:yours")
        #expect(try app.waitPanel("wallpapers") { $0.string("current") == "yours" })
        desk = try app.send("service", ["desktop": true])
        #expect(desk.strings("shown") == [own])

        // One that moves: macOS names the same file for all of them. It takes two clicks, and "Yours" leads to System Settings.
        try app.send("close")
        try app.send("service", ["desktop": "/System/Moving.heic"])
        try app.open("wallpapers")
        #expect(try app.waitPanel("wallpapers", 10) { $0.bool("moving") })
        try app.click("wall.pick:wh-abcd33-jpg")
        #expect(try app.send("service", ["desktop": true]).strings("shown") == ["/System/Moving.heic"])
        try app.click("wall.pick:wh-abcd33-jpg")
        #expect(try app.waitPanel("wallpapers", 10) { $0.string("current") == "wh-abcd33-jpg" && !$0.bool("changing") })
        try app.click("wall.pick:yours")
        #expect(try app.wait { $0.dict("popup").string("title") == "Choose your wallpaper again" })
        #expect(try app.opened().last?.contains("Wallpaper-Settings") == true)
        #expect(try app.send("service", ["desktop": true]).strings("shown") == [file.path])
        try app.send("service", ["desktop": own])
        try app.open("wallpapers")
        #expect(try app.waitPanel("wallpapers", 10) { !$0.bool("moving") && $0["cards"] as? Int == 5 })

        // Another section, the picture of the day: another list from another service.
        try app.click("wall.section:today")
        #expect(try app.waitPanel("wallpapers", 10) { $0.string("first") == "OHR.Dunes_EN-US1" && $0["cards"] as? Int == 1 })
        // When macOS doesn't take a picture, the tab says so and the desktop stays.
        try app.send("service", ["desktop": true, "refuses": true])
        try app.click("wall.pick:OHR.Dunes_EN-US1")
        #expect(try app.waitPanel("wallpapers", 10) { $0.string("trouble") == "macOS didn't take the picture" })
        #expect(try app.send("service", ["desktop": true]).strings("shown") == [own])
        #expect(pictureHasContent(try app.shot()))
        // Everything it wrote is in its own data folder.
        let files = app.dataFiles().filter { $0.hasPrefix("wallpapers/") }
        #expect(files.contains("wallpapers/list-calm.json") && files.contains("wallpapers/small/wh-abcd33-jpg.jpg"))
        #expect(Set(stub.requests.map(\.host)).isSubset(of: ["wallhaven.cc", "th.wallhaven.cc", "w.wallhaven.cc", "www.bing.com"]))
    }

    @Test func aNewWallpaperEveryDayGoesUpWithTheIslandClosed() throws {
        let stub = try StubServer()
        defer { stub.stop() }
        stub.answer(NetE2E.pictures)
        let app = try Condu(config: "[wallpapers]\nsection = \"today\"\n", env: ["CONDU_NET": stub.address])
        // Switched on while an app has the screen to itself: not now (that app's Space would take the picture)...
        try app.send("service", ["desktop": true, "fullscreen": true])
        try app.writeConfig("[wallpapers]\ndaily = true\nsection = \"today\"\n")
        #expect(try app.waitPanel("wallpapers") { $0.string("daily") == "today" })
        #expect(try app.waitPanel("wallpapers") { $0["dailyRunning"] as? Bool == false })
        #expect(try app.send("service", ["desktop": true]).strings("sets").isEmpty)
        // ...but as soon as it ends, without the tab ever being opened.
        try app.send("service", ["desktop": true, "fullscreen": false])
        try app.send("clock", ["advance": 1.0])
        #expect(try app.wait(10) { _ in (try? app.send("service", ["desktop": true]).strings("sets").count) == 1 })
        var desk = try app.send("service", ["desktop": true])
        #expect(desk.strings("sets").first?.hasSuffix("/wallpapers/OHR.Dunes_EN-US1_640x360.jpg") == true)
        #expect(try app.panel("wallpapers").string("daily") == "today")
        // A screen connected later still shows a picture of ours of days ago: it gets today's, and no service is asked.
        let today = desk.strings("sets")[0]
        stub.forget()
        try app.send("service", ["desktop": true, "connect": today.replacingOccurrences(of: "Dunes", with: "Older")])
        #expect(try app.wait(10) { _ in (try? app.send("service", ["desktop": true]).strings("shown")) == [today, today] })
        #expect(stub.requests.isEmpty)
        // Later the same day, and after a restart on the same day: not again.
        try app.send("clock", ["advance": 3.0 * 3600])
        try app.restart()
        usleep(600_000)
        desk = try app.send("service", ["desktop": true])
        #expect(desk.strings("sets").isEmpty, "this run's desktop was not changed: today's picture went up before")
        // Switched off in config.toml: the next day nothing goes up.
        try app.writeConfig("[wallpapers]\ndaily = false\n")
        #expect(try app.waitPanel("wallpapers") { $0.string("daily").isEmpty })
        stub.forget()
        try app.send("clock", ["advance": 26.0 * 3600])
        usleep(400_000)
        #expect(stub.requests.isEmpty)
    }

    @Test func theIslandTakesItsColoursFromTheDesktopsPicture() throws {
        let app = try Condu(config: "theme = \"wallpaper\"\n")
        let blue = app.root.appendingPathComponent("blue.jpg"), orange = app.root.appendingPathComponent("orange.jpg")
        try stubPicture(640, 360, red: 0.1, green: 0.3, blue: 0.95).write(to: blue)
        try stubPicture(640, 360, red: 0.95, green: 0.5, blue: 0.1).write(to: orange)
        func accent(_ s: [String: Any]) -> [Int] {
            let hex = s.dict("theme").string("accent").dropFirst()
            return stride(from: 0, to: 6, by: 2).compactMap { i in
                Int(hex.dropFirst(i).prefix(2), radix: 16)
            }
        }
        try app.send("service", ["desktop": blue.path])
        #expect(try app.wait { let a = accent($0); return a.count == 3 && a[2] > a[0] + 40 }, "a blue picture: a blue accent")
        try app.open("notes")
        #expect(pictureHasContent(try app.shot()))
        try app.send("service", ["desktop": orange.path])
        #expect(try app.wait { let a = accent($0); return a.count == 3 && a[0] > a[2] + 40 }, "an orange one: a warm accent")
        // Another theme: the picture is no longer looked at.
        try app.writeConfig("theme = \"black\"\n")
        #expect(try app.wait { $0.dict("theme").string("backdrop") == "solid" })
    }

    /// The real services, asked by the real app. Only by hand:
    ///     CONDU_LIVE_NET=1 make e2e
    /// What is sent is what a made-up user would send: the name "London".
    /// The desktop is still only remembered.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CONDU_LIVE_NET"] == "1", "set CONDU_LIVE_NET=1 to ask the real services"))
    func theRealServicesAnswerTheRealApp() throws {
        let app = try Condu(config: "[widgets]\nplace = \"London\"\n", env: ["CONDU_NET": "live"])
        try app.open("widgets")
        #expect(try app.waitPanel("widgets", 20) { $0.dict("weather").bool("report") })
        #expect(try app.panel("widgets").dict("weather")["days"] as? Int == 4)
        #expect(pictureHasContent(try app.shot()))
        try app.open("wallpapers")
        try app.click("wall.section:today")
        #expect(try app.waitPanel("wallpapers", 40) { ($0["pictures"] as? Int ?? 0) >= 8 && !$0.bool("looking") && ($0["cards"] as? Int ?? 0) >= 8 })
        let first = try app.panel("wallpapers").string("first")
        #expect(first.hasPrefix("OHR."))
        try app.click("wall.pick:\(first)")
        #expect(try app.waitPanel("wallpapers", 40) { $0.string("current") == first && !$0.bool("changing") })
        let sets = try app.send("service", ["desktop": true]).strings("sets")
        #expect(sets.count == 1)
        #expect(sets.first.map { pixelSize(URL(fileURLWithPath: $0)) } == [640, 360])
        #expect(pictureHasContent(try app.shot()))
    }
}
