import Foundation
import Testing
@testable import ConduCore

private func json(_ text: String) -> Any? {
    try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
}

@Suite struct NetRulesTests {
    @Test func queryValuesArePercentEncoded() {
        #expect(NetRules.encode("AC/DC & Me ü") == "AC%2FDC%20%26%20Me%20%C3%BC")
        #expect(NetRules.encode("a-b_c.d~") == "a-b_c.d~")
    }

    @Test func onlyHttpsWithAHostIsAsked() {
        #expect(NetRules.allowed("https://api.open-meteo.com/v1/forecast?latitude=1"))
        for bad in ["http://example.com/", "file:///etc/hosts", "ftp://example.com/x", "https://", "example.com", "", "https://user:pw@example.com/",
                    "javascript:alert(1)"] {
            #expect(!NetRules.allowed(bad), "\(bad)")
        }
    }

    @Test func underTestEveryRequestGoesToTheStubOnThisMac() {
        let stub = "http://127.0.0.1:8123"
        #expect(NetRules.rewritten("https://api.open-meteo.com/v1/forecast?latitude=1.5&x=a%20b", stub: stub)
            == "http://127.0.0.1:8123/api.open-meteo.com/v1/forecast?latitude=1.5&x=a%20b")
        #expect(NetRules.rewritten("https://picsum.photos", stub: stub) == "http://127.0.0.1:8123/picsum.photos")
        #expect(NetRules.rewritten("http://example.com/x", stub: stub) == nil, "what isn't allowed isn't asked of the stub either")
        for elsewhere in ["http://example.com:80", "https://127.0.0.1:8123", "http://127.0.0.1", "http://10.0.0.5:8123"] {
            #expect(NetRules.rewritten("https://example.com/x", stub: elsewhere) == nil, "\(elsewhere)")
        }
    }

    @Test func aRedirectIsFollowedOnlyToHttps() {
        #expect(NetRules.mayRedirect(to: "https://elsewhere.example.com/a", stub: nil))
        #expect(!NetRules.mayRedirect(to: "http://elsewhere.example.com/a", stub: nil))
        #expect(!NetRules.mayRedirect(to: "file:///etc/passwd", stub: nil))
        #expect(NetRules.mayRedirect(to: "http://127.0.0.1:8123/x", stub: "http://127.0.0.1:8123"))
        #expect(!NetRules.mayRedirect(to: "http://127.0.0.1:9999/x", stub: "http://127.0.0.1:8123"))
        #expect(!NetRules.mayRedirect(to: "http://127.0.0.1:8123/x", stub: nil))
        #expect(!NetRules.mayRedirect(to: "https://elsewhere.example.com/a", stub: "http://127.0.0.1:8123"), "under test nothing leaves this Mac")
    }
}

@Suite struct WeatherTests {
    static let answer = """
    {"current":{"time":"2026-12-06T21:00","temperature_2m":9.0,"apparent_temperature":7.1,"weather_code":3,"is_day":0},
     "daily":{"time":["2026-12-06","2026-12-07"],"weather_code":[3,61],"temperature_2m_max":[9.4,8.9],"temperature_2m_min":[8.7,-7.4]}}
    """
    static let london = WeatherPlace(name: "London", country: "GB", latitude: 51.5, longitude: -0.12)
    static let hit = #"{"results":[{"name":"London","country_code":"GB","latitude":51.5,"longitude":-0.12}]}"#

    @Test func theUnitIsThePlacesOwnUnlessChosen() {
        #expect(!Weather.fahrenheit(.auto, country: "IN"))
        #expect(Weather.fahrenheit(.auto, country: "US"))
        #expect(!Weather.fahrenheit(.auto, country: ""))
        #expect(Weather.fahrenheit(.fahrenheit, country: "IN"))
        #expect(!Weather.fahrenheit(.celsius, country: "US"))
        #expect(Weather.degreesUnit(19.4, fahrenheit: false) == "19°C")
        #expect(Weather.degreesUnit(19.4, fahrenheit: true) == "67°F")
    }

    @Test func readsTheServicesAnswer() {
        let r = Weather.parseReport(WeatherTests.london, json(WeatherTests.answer))
        #expect(r?.place == "London")
        #expect(r?.country == "GB")
        #expect(r?.now == 9.0)
        #expect(r?.feels == 7.1)
        #expect(r?.words == "Cloudy")
        #expect(r?.isDay == false)
        #expect(r?.days.count == 2)
        #expect(r?.days.last == DayAhead(day: Day(year: 2026, month: 12, day: 7), sky: .rain, high: 8.9, low: -7.4))
    }

    @Test func anAnswerWithoutAPlaceOrWeatherIsNoAnswer() {
        #expect(Weather.parsePlace(json(#"{"generationtime_ms":0.1}"#)) == nil)
        #expect(Weather.parseReport(WeatherTests.london, json(#"{"error":true}"#)) == nil)
        #expect(Weather.parseReport(WeatherTests.london, nil) == nil)
        #expect(Weather.parsePlace(json(WeatherTests.hit)) == WeatherTests.london)
        #expect(Weather.parsePlace(json(#"{"results":[{"name":"X","latitude":true,"longitude":1}]}"#)) == nil, "true is no number")
    }

    @Test func numbersNoWeatherHasAreNoAnswer() {
        let hot = WeatherTests.answer.replacingOccurrences(of: "9.0", with: "1e300")
        #expect(Weather.parseReport(WeatherTests.london, json(hot)) == nil)
        let far = WeatherTests.answer.replacingOccurrences(of: "2026-12-07", with: "9223372036854775807-12-07")
        #expect(Weather.parseReport(WeatherTests.london, json(far))?.days.map(\.day) == [Day(year: 2026, month: 12, day: 6)])
    }

    @Test func degreesRoundInEitherUnit() {
        #expect(Weather.degrees(9.4, fahrenheit: false) == "9°")
        #expect(Weather.degrees(-0.4, fahrenheit: false) == "0°")
        #expect(Weather.degrees(0, fahrenheit: true) == "32°")
        #expect(Weather.degrees(37, fahrenheit: true) == "99°")
    }

    @Test func unknownCodesStillHaveAPicture() {
        #expect(Weather.describe(95).sky == .storm)
        #expect(Weather.describe(1234).sky == .cloudy)
        #expect(Weather.describe(0).words == "Clear sky")
        #expect(Weather.describe(73).sky == .snow)
        #expect(Weather.describe(81).words == "Showers")
    }

    @Test func thePlaceIsLookedUpThenItsWeatherAndOnlyThose() {
        var asked: [String] = []
        func answer(_ url: String) -> Any? {
            asked.append(url)
            return json(url.contains("geocoding") ? WeatherTests.hit : WeatherTests.answer)
        }
        let got = Weather.find("São Paulo", json: answer).flatMap { Weather.report(at: $0, json: answer) }
        #expect((try? got.get())?.place == "London")
        #expect(asked == ["https://geocoding-api.open-meteo.com/v1/search?name=S%C3%A3o%20Paulo&count=1&language=en&format=json",
                          "https://api.open-meteo.com/v1/forecast?latitude=51.50&longitude=-0.12&current=temperature_2m,apparent_temperature,weather_code,is_day"
                              + "&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=4"])
        #expect(asked.allSatisfy(NetRules.allowed))
    }

    @Test func whatGoesWrongIsToldApart() {
        #expect(Weather.find("x") { _ in nil } == .failure(.offline))
        #expect(Weather.find("Qqzzxxyyvv") { _ in json("{}") } == .failure(.noSuchPlace))
        let london = WeatherPlace(name: "London", country: "GB", latitude: 51.5, longitude: -0.12)
        #expect(Weather.report(at: london) { _ in nil } == .failure(.offline))
    }

    @Test func weatherIsAskedAgainAfterHalfAnHourOrSoonerAfterAFailure() {
        #expect(Weather.stale(asked: nil, failed: false, now: 0))
        #expect(!Weather.stale(asked: 1000, failed: false, now: 1000 + 29 * 60_000))
        #expect(Weather.stale(asked: 1000, failed: false, now: 1000 + 30 * 60_000))
        #expect(Weather.stale(asked: 86_400_000, failed: false, now: 1000), "the clock was set back: asked in what is now the future")
        #expect(!Weather.stale(asked: 1000, failed: true, now: 1000 + 19_000))
        #expect(Weather.stale(asked: 1000, failed: true, now: 1000 + 20_000))
    }
}

@Suite struct WallSourcesTests {
    static let hd = PixelSize(1920, 1080)

    @Test func bingsListIsReadAndWhatCannotBeUsedSkipped() {
        let got = WallSources.parseBing(json("""
        {"images":[{"urlbase":"/th?id=OHR.OldTown_EN-US123","title":" An old town "},{"urlbase":"/th?id=OHR.../../evil","title":"x"},
                   {"urlbase":"https://elsewhere/OHR.A_1"},{"title":"no address"}]}
        """))
        #expect(got == [WallPicture(id: "OHR.OldTown_EN-US123", title: "An old town")])
        #expect(WallSources.parseBing(json("{}")).isEmpty)
    }

    @Test func wallhavenGivesOnlySafePicturesItCanShow() {
        let (got, pages) = WallSources.parseWallhaven(json("""
        {"meta":{"last_page":12},"data":[{"id":"ly9qzq","file_type":"image/jpeg","purity":"sfw"},{"id":"9mjoy1","file_type":"image/png","purity":"sfw"},
          {"id":"aaaaaa","file_type":"image/png","purity":"sketchy"},{"id":"../../x","file_type":"image/png","purity":"sfw"},
          {"id":"bbbbbb","file_type":"video/mp4","purity":"sfw"}]}
        """))
        #expect(got.map { $0.id } == ["wh-ly9qzq-jpg", "wh-9mjoy1-png"])
        #expect(pages == 12)
        let none = WallSources.parseWallhaven(json("{}"))
        #expect(none.pictures.isEmpty)
        #expect(none.pages == 1)
    }

    @Test func photosAreTheWideOnesWithTheirMaker() {
        let got = WallSources.parsePicsum(json("""
        [{"id":"1015","author":"Someone","width":6000,"height":4000},{"id":"7","author":"Other","width":3000,"height":4000},
         {"id":"x/..","author":"Other","width":6000,"height":4000}]
        """))
        #expect(got == [WallPicture(id: "ps-1015", title: "Photo by Someone")])
    }

    @Test func everyDayHasAnotherPageUntilAllWereShown() {
        let pages = (0..<12).map { WallSources.page(of: 20_000 + $0, pages: 12).page }
        #expect((1...12).allSatisfy { pages.contains($0) })
        // The next time round another of the page's pictures comes first.
        #expect(WallSources.page(of: 20_012, pages: 12).page == WallSources.page(of: 20_000, pages: 12).page)
        #expect(WallSources.page(of: 20_012, pages: 12).round == WallSources.page(of: 20_000, pages: 12).round + 1)
        #expect(WallSources.page(of: 5, pages: 1).page == 1)
    }

    @Test func searchesAskForSafePicturesAsLargeAsTheScreen() {
        for s in WallSection.allCases {
            guard let (kind, q) = s.search else { continue }
            let url = WallSources.wallhavenSearch(kind: kind, query: q, page: 3, size: WallSourcesTests.hd)
            #expect(url.contains("purity=100&") && url.contains("atleast=1920x1080") && url.contains("ratios=16x9") && !url.contains(" "), "\(url)")
            #expect(NetRules.allowed(url))
        }
        #expect(WallSources.ratio(PixelSize(3440, 1440)) == "21x9")
        #expect(WallSources.ratio(PixelSize(1080, 1920)) == "9x16")
        #expect(WallSources.ratio(PixelSize(1920, 1200)) == "16x9")
        #expect(WallSources.ratio(PixelSize(2940, 1912)) == "16x9", "a MacBook's screen")
        #expect(WallSources.wallhavenSearch(kind: "100", query: "a", page: 1, size: PixelSize(7680, 4320)).contains("atleast=3840x2160"))
    }

    @Test func addressesStayOnTheServicesOwnHosts() {
        let hd = WallSourcesTests.hd
        #expect(WallSources.address("wh-ly9qzq-png", size: hd, small: false) == "https://w.wallhaven.cc/full/ly/wallhaven-ly9qzq.png")
        #expect(WallSources.address("wh-ly9qzq-png", size: hd, small: true) == "https://th.wallhaven.cc/lg/ly/ly9qzq.jpg")
        #expect(WallSources.address("ps-1015", size: hd, small: false) == "https://picsum.photos/id/1015/1920/1080.jpg")
        #expect(WallSources.address("OHR.A_1", size: hd, small: true)?.hasPrefix("https://www.bing.com/th?id=OHR.A_1_UHD.jpg&w=320&h=180") == true)
        for bad in ["wh-ly", "x-1", "OHR.a/../b", "OHR.a&url=evil", "wh-a-jpg"] {
            #expect(WallSources.address(bad, size: hd, small: false) == nil, "\(bad)")
        }
    }

    @Test func aFileNameLeadsBackToItsPicture() {
        for id in ["OHR.OldTown_EN-US123", "wh-ly9qzq-jpg", "ps-1015"] {
            #expect(WallSources.id(ofFile: WallSources.fileName(id, size: WallSourcesTests.hd)) == id)
        }
        #expect(WallSources.id(ofFile: "yours-0.jpg") == nil)
        #expect(WallSources.id(ofFile: "holiday.png") == nil)
    }

    @Test func onlyPicturesAreKept() {
        var j = Data([0xFF, 0xD8, 0xFF, 0xE0])
        #expect(!WallSources.isPicture(j))
        j.append(Data(count: 5000))
        #expect(WallSources.isPicture(j))
        #expect(!WallSources.isPicture(Data(repeating: 0x3C, count: 5000)))
        #expect(WallSources.isPicture(Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + Data(count: 2000)))
    }

    @Test func sectionNamesReadBackFromTheConfig() {
        #expect(WallSection.allCases.map { $0.rawValue } == ["calm", "anime", "ghibli", "nature", "space", "city", "minimal", "today", "photos"])
        #expect(WallSection(rawValue: "ghibli") == .ghibli)
        #expect(WallSection(rawValue: "nowhere") == nil)
        #expect(WallSection.allCases.allSatisfy { !$0.title.isEmpty })
        #expect(WallSources.listFile(.calm) == "list-calm.json")
    }

    @Test func aSectionNobodyKnowsInTheSettingsIsReportedAndCalmIsUsed() {
        let (config, problems) = Config.parse("[wallpapers]\ndaily = true\nsection = \"nowhere\"\n")
        #expect(config.wallpapers.section == "calm")
        #expect(config.wallpapers.daily)
        #expect(problems.map(\.key) == ["wallpapers.section"])
        let (fine, none) = Config.parse("[wallpapers]\nsection = \"space\"\n")
        #expect(fine.wallpapers.section == "space")
        #expect(none.isEmpty)
    }

    static func wallhavenPage(_ ids: [String], pages: Int) -> String {
        let data = ids.map { #"{"id":"\#($0)","file_type":"image/jpeg","purity":"sfw"}"# }.joined(separator: ",")
        return #"{"meta":{"last_page":\#(pages)},"data":[\#(data)]}"#
    }

    @Test func aSectionsDayAsksThePageOfThatDayAndTurnsTheListEachRound() {
        var asked: [String] = []
        let got = WallSources.fetch(.nature, day: 20_000, size: WallSourcesTests.hd) { url in
            asked.append(url)
            return json(WallSourcesTests.wallhavenPage(["aaaa1", "aaaa2", "aaaa3"], pages: 500))
        }
        #expect(asked.count == 1)
        #expect(asked.first?.contains("page=\(1 + 20_000 % 30)") == true)
        // Day 20 000 is in round 666 of the 30 pages: 666 % 3 = 0, so the list is as it came.
        #expect(got?.map { $0.id } == ["wh-aaaa1-jpg", "wh-aaaa2-jpg", "wh-aaaa3-jpg"])
        let later = WallSources.fetch(.nature, day: 20_000 + 30, size: WallSourcesTests.hd) { _ in
            json(WallSourcesTests.wallhavenPage(["aaaa1", "aaaa2", "aaaa3"], pages: 500))
        }
        #expect(later?.first?.id == "wh-aaaa2-jpg", "the next round another one is first")
    }

    @Test func aSectionWithFewPagesGoesThroughThoseOnly() {
        var asked: [String] = []
        let got = WallSources.fetch(.ghibli, day: 20_003, size: WallSourcesTests.hd) { url in
            asked.append(url)
            return json(WallSourcesTests.wallhavenPage(url.hasSuffix("page=5") ? ["bbbb1", "bbbb1", "bbbb2"] : ["aaaa1"], pages: 7))
        }
        // 20 003 = 30 * 666 + 23 → page 24 first; of 7 pages it is 20 003 % 7 + 1 = 5.
        #expect(asked.count == 2)
        #expect(asked.first?.hasSuffix("page=24") == true)
        #expect(asked.last?.hasSuffix("page=5") == true)
        #expect(Set(got?.map { $0.id } ?? []) == ["wh-bbbb1-jpg", "wh-bbbb2-jpg"], "each picture once")
    }

    @Test func noAnswerIsNotAnEmptyList() {
        for s in WallSection.allCases {
            #expect(WallSources.fetch(s, day: 20_000, size: WallSourcesTests.hd) { _ in nil } == nil, "\(s)")
        }
        #expect(WallSources.fetch(.photos, day: 20_000, size: WallSourcesTests.hd) { _ in json("[]") } == [])
        var asked: [String] = []
        let today = WallSources.fetch(.today, day: 20_000, size: WallSourcesTests.hd) { url in
            asked.append(url)
            return json(#"{"images":[{"urlbase":"/th?id=OHR.A_1","title":"A"}]}"#)
        }
        #expect(today == [WallPicture(id: "OHR.A_1", title: "A")], "the same picture on both pages counts once")
        #expect(asked.count == 2)
        #expect(asked.allSatisfy { $0.hasPrefix("https://www.bing.com/HPImageArchive.aspx?format=js&") })
    }

    @Test func aServiceThatListsWithoutEndGivesNoMorePicturesThanTheMost() {
        // A card of up to 4 MB is fetched for every picture listed.
        let ids = 10_000..<10_500
        let answers: [WallSection: String] = [
            .nature: WallSourcesTests.wallhavenPage(ids.map { "a\($0)" }, pages: 500),
            .photos: "[" + ids.map { #"{"id":"\#($0)","width":300,"height":200,"author":"A"}"# }.joined(separator: ",") + "]",
            .today: #"{"images":["# + ids.map { #"{"urlbase":"/th?id=OHR.A\#($0)","title":"A"}"# }.joined(separator: ",") + "]}",
        ]
        for (section, answer) in answers {
            let got = WallSources.fetch(section, day: 20_000, size: WallSourcesTests.hd) { _ in json(answer) }
            #expect(got?.count == 64, "\(section)")
        }
    }

    @Test func aListIsKeptForItsDayButThePictureOfTheDayIsAlwaysAskedFor() {
        let listed = WallListed(day: 20_000, pictures: [WallPicture(id: "ps-1", title: "")])
        #expect(WallSources.stillGood(listed, section: .calm, day: 20_000))
        #expect(!WallSources.stillGood(listed, section: .calm, day: 20_001))
        #expect(!WallSources.stillGood(listed, section: .today, day: 20_000))
        #expect(!WallSources.stillGood(WallListed(day: 20_000), section: .calm, day: 20_000))
    }
}

@Suite struct WallDeskTests {
    static let folder = "/Users/sam/Library/Application Support/Condu/wallpapers"

    private func slot(_ path: String, _ screen: String = "A") -> DeskSlot {
        DeskSlot(screen: screen, path: path)
    }

    @Test func ourPicturesOnTheDesktopAreRecognised() {
        let f = WallDeskTests.folder
        #expect(WallDesk.current([slot("\(f)/OHR.OldTown_EN-US123_1920x1080.jpg")], folder: f) == .picture("OHR.OldTown_EN-US123"))
        // The same file elsewhere, another of the folder's files, no picture.
        for other in ["/Users/sam/Pictures/OHR.OldTown_EN-US123_1920x1080.jpg", "\(f)/kept.json", "\(f)/small/ps-7.jpg", ""] {
            #expect(WallDesk.current([slot(other)], folder: f) == .yours, "\(other)")
        }
        #expect(WallDesk.current([], folder: f) == .yours)
        #expect(WallDesk.current([slot("/System/Library/Desktop Pictures/Hills.heic"), slot("\(f)/ps-7_1920x1080.jpg", "B")], folder: f) == .picture("ps-7"))
    }

    @Test func keptStateReadsBackAndAnOldFileStillReads() throws {
        let k = WallKept(yours: [slot("/Users/sam/Pictures/own.jpg")], daily: "OHR.X_1", byHand: true)
        #expect(try JSONDecoder().decode(WallKept.self, from: JSONEncoder().encode(k)) == k)
        #expect(try JSONDecoder().decode(WallKept.self, from: Data("{}".utf8)) == WallKept())
    }

    @Test func theUsersOwnWallpaperIsRememberedBeforeOursGoesUp() {
        let f = WallDeskTests.folder
        let first = WallDesk.remember([slot("/Users/sam/Pictures/own.jpg")], WallKept(), folder: f)
        #expect(first.yours == [slot("/Users/sam/Pictures/own.jpg")])
        // Ours is up now: what was remembered stays.
        let second = WallDesk.remember([slot("\(f)/ps-7_1920x1080.jpg")], first, folder: f)
        #expect(second == first)
        // The user put up another of their own since: that one is remembered now.
        let third = WallDesk.remember([slot("/Users/sam/Pictures/new.png")], second, folder: f)
        #expect(third.yours == [slot("/Users/sam/Pictures/new.png")])
        #expect(WallDesk.remember([slot("/Users/sam/Pictures/new.png")], third, folder: f) == third)
    }

    @Test func anEmptyDesktopNeverReplacesThePictureRemembered() {
        let f = WallDeskTests.folder
        let kept = WallKept(yours: [slot("/Users/sam/Pictures/own.jpg")])
        #expect(!WallDesk.isNewOwn(slot(""), kept, folder: f))
        // A desktop without a picture is remembered when nothing was yet.
        #expect(WallDesk.isNewOwn(slot(""), WallKept(), folder: f))
        #expect(WallDesk.isNewOwn(slot("/Users/sam/Pictures/new.jpg"), kept, folder: f))
        #expect(!WallDesk.isNewOwn(slot("\(f)/ps-7_1920x1080.jpg"), kept, folder: f))
    }

    @Test func onlyAScreenWithAnOlderPictureOfOursIsBehind() {
        let f = WallDeskTests.folder
        let now = [slot("\(f)/ps-7_1920x1080.jpg", "A"), slot("\(f)/ps-3_2940x1912.jpg", "B"), slot("/Users/sam/Pictures/own.jpg", "C"), slot("", "D"),
                   slot("\(f)/ps-7_640x360.jpg", "E")]
        #expect(WallDesk.behind(now, WallKept(daily: "ps-7"), folder: f) == ["B"], "not today's in another size, nor the user's own")
        #expect(WallDesk.behind(now, WallKept(daily: "ps-7", byHand: true), folder: f).isEmpty)
        #expect(WallDesk.behind(now, WallKept(), folder: f).isEmpty, "none went up by itself yet")
        #expect(WallDesk.allShow(now, "\(f)/ps-3_2940x1912.jpg", on: ["B"]) && !WallDesk.allShow(now, "x", on: ["gone"]))
    }

    @Test func eachScreenKeepsItsOwnPicture() {
        let kept = WallKept(yours: [slot("/p/a.jpg", "A"), slot("/p/b.jpg", "B")], daily: "d")
        // The other screen's stays when one gets a new picture.
        let next = WallDesk.withOwn(kept, slot("/p/b2.png", "B"))
        #expect(next == WallKept(yours: [slot("/p/a.jpg", "A"), slot("/p/b2.png", "B")], daily: "d"))
        // Going back: A its own, B gone, C (new) the first there is.
        let back = WallDesk.ownSlots(next, now: [slot("x", "A"), slot("x", "C")])
        #expect(back == [slot("/p/a.jpg", "A"), slot("/p/a.jpg", "C")])
        #expect(WallDesk.ownSlots(WallKept(), now: [slot("x", "A")]) == [slot("", "A")])
    }

    @Test func picturesOnTheDesktopTheNewestAndTheUsersOwnAreNeverDeleted() {
        let f = WallDeskTests.folder
        var files: [(name: String, written: Double)] = (0..<20).map { ("ps-\($0)_1920x1080.jpg", Double($0)) }
        files += [("kept.json", 99), ("list-calm.json", 99), ("holiday.jpg", 0)]
        let shown = [slot("\(f)/ps-3_1920x1080.jpg"), slot("/Users/sam/Pictures/own.jpg", "B")]
        let go = WallDesk.canGo(files, slots: shown, folder: f)
        // The twelve newest stay (8…19), and so does the one a screen shows.
        #expect(Set(go) == Set([0, 1, 2, 4, 5, 6, 7].map { "ps-\($0)_1920x1080.jpg" }))
    }

    @Test func nothingIsDeletedWhileTheMacDoesNotSayWhatItShows() {
        let f = WallDeskTests.folder
        let files: [(name: String, written: Double)] = (0..<20).map { ("ps-\($0)_1920x1080.jpg", Double($0)) }
        for slots in [[], [slot("")], [slot("/Users/sam/a.jpg"), slot("", "B")]] {
            #expect(WallDesk.canGo(files, slots: slots, folder: f).isEmpty)
        }
    }

    @Test func theUsersOwnPictureIsNotReadWhereTheMacWouldAskFirst() {
        let home = "/Users/sam"
        for fine in ["/System/Library/Desktop Pictures/Hills.heic", "/Users/sam/Pictures/own.jpg", "/Library/Desktop Pictures/a.jpg"] {
            #expect(WallDesk.readsWithoutAsking(fine, home: home), "\(fine)")
        }
        for asks in ["/Users/sam/Desktop/a.jpg", "/Users/sam/Documents/x/a.jpg", "/Users/sam/Downloads/a.jpg", "/Volumes/Stick/a.jpg",
                     "/Users/sam/Library/Mobile Documents/com~apple~CloudDocs/a.jpg", "", "a.jpg"] {
            #expect(!WallDesk.readsWithoutAsking(asks, home: home), "\(asks)")
        }
    }

    @Test func howTheUsersOwnPictureWasFittedGoesBackWithIt() {
        let own = DeskSlot(screen: "A", path: "/p/a.jpg", scaling: 3, clipping: false)
        let kept = WallDesk.remember([own], WallKept(), folder: WallDeskTests.folder)
        #expect(WallDesk.ownSlots(kept, now: [slot("x", "A")]) == [own])
    }

    @Test func aChangeCountsOnlyOnceTheDesktopReportsIt() {
        // As measured on macOS 26: the old path for a moment, then the new one.
        var asked = 0, paused = 0
        let slow: () -> [DeskSlot] = {
            asked += 1
            return [self.slot(asked < 4 ? "/p/old.jpg" : "/p/new.jpg")]
        }
        #expect(WallDesk.settled({ WallDesk.allShow($0, "/p/new.jpg") }, now: slow, pause: { paused += 1 }))
        #expect(asked == 4)
        #expect(paused == 3)
        // One that never comes is given up after the tries allowed, without a last useless wait.
        asked = 0
        paused = 0
        let never = WallDesk.settled({ WallDesk.allShow($0, "/p/new.jpg") }, now: { asked += 1; return [self.slot("")] }, tries: 5, pause: { paused += 1 })
        #expect(!never)
        #expect(asked == 5 && paused == 4)
        #expect(!WallDesk.allShow([], "/p/new.jpg"))
        #expect(!WallDesk.allShow([slot("/p/new.jpg"), slot("/p/old.jpg", "B")], "/p/new.jpg"), "every screen, not just one")
        #expect(WallDesk.settleStep * Double(WallDesk.settleTries) == 5)
    }

    @Test func theUsersOwnIsBackWhenItShowsOrAtLeastNothingOfOursDoes() {
        let f = WallDeskTests.folder
        let wanted = [slot("/System/Library/Desktop Pictures/Hills.heic")]
        #expect(!WallDesk.ownIsBack([slot("\(f)/ps-7_1920x1080.jpg")], wanted: wanted, folder: f), "ours is still reported")
        #expect(WallDesk.ownIsBack(wanted, wanted: wanted, folder: f))
        // macOS may report a system wallpaper under another name than it was given: ours is gone, that is enough.
        #expect(WallDesk.ownIsBack([slot("/System/Library/Desktop Pictures/.thumbnails/Hills.heic")], wanted: wanted, folder: f))
        #expect(!WallDesk.ownIsBack([], wanted: wanted, folder: f))
    }

    @Test func cardsNoSectionListsAnyMoreCanGo() {
        let listed = [WallPicture(id: "ps-1", title: ""), WallPicture(id: "wh-abcd12-jpg", title: "")]
        #expect(WallDesk.cardsToGo(["ps-1.jpg", "ps-2.jpg", "wh-abcd12-jpg.jpg"], listed: listed) == ["ps-2.jpg"])
    }

    @Test func theCardsAreTodaysThenTheUsersOwnThenTheRest() {
        let p = ["ps-1", "ps-2", "ps-3"].map { WallPicture(id: $0, title: "") }
        #expect(WallDesk.cards(p) == [.picture("ps-1"), .yours, .picture("ps-2"), .picture("ps-3")])
        #expect(WallDesk.cards([]) == [.yours])
        #expect(WallPick(name: "yours") == .yours)
        #expect(WallPick(name: "ps-1") == .picture("ps-1"))
        #expect(WallPick.picture("ps-1").name == "ps-1")
    }

    @Test func ofTheClicksMadeWhileAPictureGoesUpTheLastOneCounts() {
        var c = WallChanges()
        let a = WallPick.picture("ps-1"), b = WallPick.picture("ps-2"), d = WallPick.yours
        let first = c.click(a)
        #expect(first == a)
        let second = c.click(b)
        let third = c.click(d)
        #expect(second == nil && third == nil)
        #expect(c.marked == d)
        let next = c.done()
        #expect(next == d)
        let none = c.done()
        #expect(none == nil)
        #expect(c.marked == nil)
        // A click on the one going up takes the later click back.
        _ = c.click(a)
        _ = c.click(b)
        _ = c.click(a)
        #expect(c.marked == a)
    }

    @Test func aListIsLookedUpAgainAfterTwoHoursOrSoonerAfterAFailure() {
        #expect(WallDesk.stale(nil, now: 0, today: 1))
        #expect(!WallDesk.stale((at: 0, day: 1, ok: true), now: 60 * 60_000, today: 1))
        #expect(WallDesk.stale((at: 0, day: 1, ok: true), now: 2 * 60 * 60_000, today: 1))
        #expect(WallDesk.stale((at: 0, day: 1, ok: true), now: 1000, today: 2), "another day")
        #expect(!WallDesk.stale((at: 0, day: 1, ok: false), now: 19_000, today: 1))
        #expect(WallDesk.stale((at: 0, day: 1, ok: false), now: 20_000, today: 1))
        #expect(WallDesk.dailyDue(nil, now: 0, today: 1, section: .calm))
        #expect(!WallDesk.dailyDue((at: 0, day: 1, section: .calm, ok: true), now: 1000, today: 1, section: .calm))
        #expect(WallDesk.dailyDue((at: 0, day: 1, section: .calm, ok: true), now: 1000, today: 1, section: .space))
        #expect(WallDesk.dailyDue((at: 0, day: 1, section: .calm, ok: true), now: 1000, today: 2, section: .calm))
        // One that failed: soon again, but not with every look.
        #expect(!WallDesk.dailyDue((at: 0, day: 1, section: .calm, ok: false), now: 1000, today: 1, section: .calm))
        #expect(WallDesk.dailyDue((at: 0, day: 1, section: .calm, ok: false), now: WallDesk.retryMs, today: 1, section: .calm))
    }
}

@Suite struct WallColoursTests {
    private func fill(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ n: Int) -> [UInt8] {
        Array([[r, g, b, 255]].joined()).repeated(n)
    }

    @Test func theIslandTakesTheColourThereIsMostOf() {
        let t = WallColours.theme(of: fill(200, 110, 30, 30) + fill(20, 90, 200, 70))
        #expect(t.tint.b > t.tint.r && t.accent.b > t.accent.r, "\(t)")
        // Dark enough for white words, with an accent dark words read on.
        #expect(WallColours.lightness(t.tint) < 60)
        #expect(WallColours.lightness(t.accent) >= WallColours.accentLight)
        #expect(t.backdrop == .glass)
    }

    @Test func everyHueGivesReadableColours() {
        for h in 0..<360 {
            let c = Theme.rgb(h: Double(h), s: 1, v: 1)
            let t = WallColours.theme(of: fill(c.r, c.g, c.b, 16))
            #expect(WallColours.lightness(t.tint) < 60 && WallColours.lightness(t.accent) >= WallColours.accentLight, "\(h): \(t)")
        }
    }

    @Test func redsOnBothSidesOfZeroStayRed() {
        let t = WallColours.theme(of: fill(220, 20, 40, 10) + fill(220, 40, 20, 10))
        #expect(t.accent.r > t.accent.g && t.accent.r > t.accent.b)
        #expect(abs(Int(t.accent.g) - Int(t.accent.b)) < 12, "\(t)")
    }

    @Test func aGreyPictureGivesGrey() {
        let t = WallColours.theme(of: fill(90, 90, 90, 16))
        #expect(abs(Int(t.tint.r) - Int(t.tint.b)) < 6)
        #expect(abs(Int(t.accent.r) - Int(t.accent.b)) < 8)
        #expect(WallColours.theme(of: []).tint == t.tint)
    }
}

private extension Array where Element == UInt8 {
    func repeated(_ n: Int) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(count * n)
        for _ in 0..<n { out += self }
        return out
    }
}

@Suite struct LyricsTests {
    private func l(_ at: Int, _ text: String) -> LyricLine { LyricLine(atMs: at, text: text) }

    @Test func videoTitlesAreCleanedIntoSongAndArtist() {
        func c(_ t: String, _ a: String) -> [String] {
            let r = Lyrics.cleanTerms(title: t, artist: a)
            return [r.title, r.artist]
        }
        #expect(c("Ariana Grande - 7 rings (Official Video)", "ArianaGrandeVevo") == ["7 rings", "Ariana Grande"])
        #expect(c("Blinding Lights [Official Audio]", "The Weeknd - Topic") == ["Blinding Lights", "The Weeknd"])
        #expect(c("Dark Romance | Playlist", "Beautii") == ["Dark Romance", "Beautii"])
        #expect(c("Yesterday", "The Beatles") == ["Yesterday", "The Beatles"])
    }

    @Test func parsesMultipleStampsPerLine() {
        #expect(Lyrics.parse("[00:12.50][01:02]Chorus\n[00:05.1] Verse one ") == [l(5100, "Verse one"), l(12_500, "Chorus"), l(62_000, "Chorus")])
    }

    @Test func ignoresMetadataTags() {
        #expect(Lyrics.parse("[ar:Someone]\n[ti:Song]\n[length: 03:20]\n[00:01.00]Hi\nno stamp here") == [l(1000, "Hi")])
    }

    @Test func stampsOutsideTheTimelineDoNotWrapToTheStart() {
        #expect(Lyrics.parse("[71582:47.295]last\n[71582:47.296]overflow\n[00:01]first") == [l(1000, "first"), l(Int(UInt32.max), "last")])
        #expect(Lyrics.stamp("4294967295:59") == nil)
    }

    @Test func threeDigitFractionsAreMilliseconds() {
        #expect(Lyrics.parse("[00:01.250]x") == [l(1250, "x")])
    }

    @Test func currentLineBeforeFirstIsNone() {
        let v = [l(5000, "a"), l(9000, "b")]
        #expect(Lyrics.currentLine(v, at: 4999) == nil)
        #expect(Lyrics.currentLine([], at: 10) == nil)
    }

    @Test func currentLinePicksLastStarted() {
        let v = [l(5000, "a"), l(9000, "b"), l(12_000, "c")]
        #expect(Lyrics.currentLine(v, at: 5000) == 0)
        #expect(Lyrics.currentLine(v, at: 11_999) == 1)
        #expect(Lyrics.currentLine(v, at: 99_000) == 2)
    }

    @Test func aBomDoesNotHideTheFirstLine() {
        #expect(Lyrics.parse("\u{feff}[00:01]one\r\n[00:02]two") == [l(1000, "one"), l(2000, "two")])
    }

    @Test func repeatedStampsWithSpacesShareTheSameText() {
        #expect(Lyrics.parse("[00:07] \t[00:03] Chorus\n[00:09] [Outro]") == [l(3000, "Chorus"), l(7000, "Chorus"), l(9000, "[Outro]")])
    }

    @Test func onlyDigitsMakeUpATimestamp() {
        for bad in ["+1:02", "01:+2", "1:02.", "1:2.3x", "01:60", "01:12.３"] {
            #expect(Lyrics.stamp(Substring(bad)) == nil, "\(bad)")
        }
        #expect(Lyrics.stamp("1:02.3456") == 62_345)
    }

    @Test func anOffsetAppliesToTheWholeTrackEvenAfterTheFirstVerse() {
        #expect(Lyrics.parse("[00:01]one\n[offset:+250]\n[00:02]two") == [l(750, "one"), l(1750, "two")])
        #expect(Lyrics.parse("[offset:-500]\n[00:01]one") == [l(1500, "one")])
        #expect(Lyrics.parse("[offset:bad]\n[00:01]one") == [l(1000, "one")])
        #expect(Lyrics.parse("[offset:1500]\n[00:01]one") == [l(0, "one")])
    }

    @Test func theLastLineAtZeroWinsAfterAnOffset() {
        let lines = Lyrics.parse("[offset:2000]\n[00:02]b\n[00:01]a\n[00:03]c")
        #expect(Lyrics.currentLine(lines, at: 0) == 1)
        #expect(lines[1].text == "b")
        #expect(Lyrics.currentLine(lines, at: 1000) == 2)
        #expect(Lyrics.currentLine(lines, at: 999) == 1)
        #expect(Lyrics.parse("[offset:-1]\n[71582:47.295]x") == [l(Int(UInt32.max), "x")])
    }

    @Test func shortVideoMarkersOnlyMatchWholeWords() {
        #expect(Lyrics.stripNoise("Song (Birthday Mix) [HD]") == "Song (Birthday Mix)")
        #expect(Lyrics.stripNoise("Song (Nightdrive) [4K MV]") == "Song (Nightdrive)")
        #expect(Lyrics.stripNoise("Song [Official Visualizer]") == "Song")
    }

    @Test func aLaterHyphenInATrackNameDoesNotReplaceTheArtist() {
        let r = Lyrics.cleanTerms(title: "Ada — June - Live (Official Audio)", artist: "channel")
        #expect(r.artist == "Ada")
        #expect(r.title == "June - Live")
    }

    @Test func aSuffixWithoutAnArtistDoesNotMakeTheQueryEmpty() {
        #expect(Lyrics.cleanTerms(title: "Song [HD]", artist: "VEVO") == ("Song", "VEVO"))
        #expect(Lyrics.cleanTerms(title: "Song", artist: "AdaVeVo") == ("Song", "Ada"))
        #expect(Lyrics.cleanTerms(title: "Song", artist: "Ada - Topic") == ("Song", "Ada"))
    }

    @Test func theExactTrackIsAskedForFirstThenSearchedThenSearchedWithCleanTerms() {
        let q = TrackQuery(title: "Ada - June (Official Video)", artist: "AdaVEVO", album: "Months", durationMs: 200_000)
        var asked: [String] = []
        let hits = #"[{"duration":350,"syncedLyrics":"[00:01]wrong length"},{"duration":201.5,"syncedLyrics":"[00:01]la"},{"duration":200,"syncedLyrics":null}]"#
        let got = Lyrics.lookUp(q) { url in
            asked.append(url)
            // Only the search with the cleaned terms finds anything.
            return url.contains("track_name=June&") || url.hasSuffix("track_name=June") ? json(hits) : json(url.contains("/get?") ? #"{"code":404}"# : "[]")
        }
        #expect(got == [l(1000, "la")])
        #expect(asked.count == 3)
        #expect(asked[0] == "https://lrclib.net/api/get?artist_name=AdaVEVO&track_name=Ada%20-%20June%20%28Official%20Video%29&album_name=Months&duration=200")
        #expect(asked[1] == "https://lrclib.net/api/search?artist_name=AdaVEVO&track_name=Ada%20-%20June%20%28Official%20Video%29")
        #expect(asked[2] == "https://lrclib.net/api/search?artist_name=Ada&track_name=June")
        #expect(asked.allSatisfy(NetRules.allowed))
    }

    @Test func aTrackTheServiceKnowsExactlyNeedsOneRequestAndNoneFoundGivesNoLines() {
        var asked = 0
        let got = Lyrics.lookUp(TrackQuery(title: "Yesterday", artist: "The Beatles")) { _ in
            asked += 1
            return json(#"{"syncedLyrics":"[00:02]two\n[00:01]one"}"#)
        }
        #expect(got == [l(1000, "one"), l(2000, "two")])
        #expect(asked == 1)
        asked = 0
        let none = Lyrics.lookUp(TrackQuery(title: "Yesterday", artist: "The Beatles")) { _ in
            asked += 1
            return nil
        }
        #expect(none.isEmpty)
        #expect(asked == 2, "the cleaned terms are the same: not asked a third time")
    }
}
