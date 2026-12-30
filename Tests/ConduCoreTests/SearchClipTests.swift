import Foundation
import Testing
@testable import ConduCore

@Suite struct CalcTests {
    @Test func sumsAreWorkedOut() {
        #expect(Calc.eval("12*7+3") == 87)
        #expect(Calc.eval("(2+3)^2") == 25)
        #expect(Calc.eval("2^3^2") == 512)
        #expect(Calc.eval("-4+10/4") == -1.5)
        #expect(Calc.eval(" 1 + 2 * 3 ") == 7)
        #expect(Calc.eval("6x7") == 42)
        #expect(Calc.eval("6×7") == 42)
        #expect(Calc.eval("42÷6") == 7)
        #expect(Calc.eval("1.5*2") == 3)
        #expect(Calc.eval("15%") == 0.15)
        #expect(Calc.eval("200*15%") == 30)
    }

    @Test func signsAndPowers() {
        #expect(Calc.eval("-2^2") == -4)
        #expect(Calc.eval("2^-1") == 0.5)
        #expect(Calc.eval("(-2)^2") == 4)
        #expect(Calc.eval("(+4)×(-3)") == -12)
        #expect(Calc.eval("2^+3") == 8)
        #expect(Calc.eval("−2×3−4") == -10)
        #expect(Calc.eval("2^−3") == 0.125)
    }

    @Test func fromTheLeft() {
        #expect(Calc.eval("100-20-5") == 75)
        #expect(Calc.eval("100/10/2") == 5)
        #expect(Calc.eval("50-40-10") == 0)
        #expect(Calc.eval("8/2/2") == 2)
        #expect(Calc.eval("10/12") == 10.0 / 12.0)
        #expect(Calc.eval("2024-12") == 2012)
    }

    @Test func wordsBareNumbersAndDatesAreNoSums() {
        for t in ["", "42", "hello", "report 2024", "1 2+3", "3+", "*4", "(2+3", "2+3)", "1/0", "a–b", "x", "6x", "max", "2024-12-12",
                  "12/12/2024", "12.12.24", "1..2+1", "e5+1"] {
            #expect(Calc.eval(t) == nil, "\(t)")
        }
        #expect(Calc.eval(" 12 + 3 ") == 15)
    }

    @Test func numbersWithExponents() {
        #expect(Calc.eval("2.5e-3 * 1000") == 2.5)
        #expect(Calc.eval("1E+3/4") == 250)
        #expect(Calc.eval("1e−3*1000") == 1)
    }

    @Test func nothingIsTooLongOrTooDeep() {
        #expect(Calc.eval("1/" + String(repeating: "9", count: 400)) == nil)
        #expect(Calc.eval(String(repeating: "(", count: 500) + "1+1" + String(repeating: ")", count: 500)) == nil)
        #expect(Calc.eval(String(repeating: "1^", count: 500)) == nil)
        #expect(Calc.eval(String(repeating: "-", count: 500) + "1") == nil)
        #expect(Calc.eval(String(repeating: "1+", count: 500) + "1") == 501)
    }

    @Test func answersAreShownWithoutNeedlessZeros() {
        #expect(Calc.shown(87) == "87")
        #expect(Calc.shown(-1.5) == "-1.5")
        #expect(Calc.shown(1.0 / 3.0) == "0.3333333333")
        #expect(Calc.shown(1e20) == "100000000000000000000")
        #expect(Calc.shown(-0.0) == "0")
        #expect(Calc.shown(Calc.eval("1000000000000+1")!) == "1000000000001")
        #expect(Calc.shown(1e-12) == "1e-12")
        #expect(Calc.shown(-1e-12) == "-1e-12")
        #expect(Calc.shown(1e-10) == "0.0000000001")
        #expect(Calc.eval(Calc.shown(1e-12) + "*1e12") == 1)
    }
}

@Suite struct SearchRankTests {
    let apps = ["Safari", "System Settings", "Notes", "Visual Studio Code", "Numbers", "Activity Monitor", "Calculator"].map {
        SearchResult(kind: .app, name: $0, target: "/Applications/\($0).app")
    }

    @Test func theWholeNameThenItsStartThenAWordThenInitials() {
        #expect(SearchRank.score("Notes", "notes") == 0)
        #expect(SearchRank.score("Notes", "no") == 10)
        #expect(SearchRank.score("Visual Studio Code", "code") == 20)
        #expect(SearchRank.score("Visual Studio Code", "stu co") == 20)
        #expect(SearchRank.score("Visual Studio Code", "vsc") == 30)
        #expect(SearchRank.score("Activity Monitor", "tivi") == 50)
        #expect(SearchRank.score("Activity Monitor", "ti") == nil)
        #expect(SearchRank.score("Notes", "") == nil)
        #expect(SearchRank.score("Notes", "xyz") == nil)
    }

    @Test func appsComeBeforePagesAndFilesAndTheWebIsLast() {
        let files = ["/Users/x/Documents/notes on travel.txt", "/Users/x/Desktop/Notes.pdf", "/Users/x/a/Notes.pdf", "/Users/x/b/Notes.pdf"]
        let r = SearchRank.results(query: "notes", apps: apps, pages: SettingsPages.results(modern: true), files: files, home: "/Users/x")
        #expect(r.first?.name == "Notes" && r.first?.kind == .app)
        #expect(r.last?.kind == .web)
        #expect(r.filter { $0.name == "Notes.pdf" }.count == 2, "no more than two files of one name")
        #expect(r.first { $0.kind == .file }?.detail == "~/Desktop")
    }

    @Test func aSettingsPageIsFoundByWhatPeopleCallIt() {
        let pages = SettingsPages.results(modern: true)
        let r = SearchRank.results(query: "brightness", apps: apps, pages: pages, files: [], home: "")
        #expect(r.first?.name == "Displays")
        #expect(r.first?.target == "x-apple.systempreferences:com.apple.Displays-Settings.extension")
        #expect(SettingsPages.results(modern: false).first { $0.result.name == "Displays" }?.result.target
            == "x-apple.systempreferences:com.apple.preference.displays")
        #expect(SettingsPages.address(.wifi, modern: false) == "x-apple.systempreferences:com.apple.preference.network", "what Quick Controls opens there")
        #expect(SearchRank.results(query: "dark mode", apps: [], pages: pages, files: [], home: "").first?.name == "Appearance")
    }

    @Test func anAppIsFoundByItsNameInTheUsersLanguageAndByItsFile() {
        let local = [SearchResult(kind: .app, name: "Hesap Makinesi", target: "/System/Applications/Calculator.app")]
        #expect(SearchRank.results(query: "calc", apps: local, pages: [], files: [], home: "").first?.name == "Hesap Makinesi")
        #expect(SearchRank.results(query: "hesap", apps: local, pages: [], files: [], home: "").first?.name == "Hesap Makinesi")
        #expect(SearchRank.results(query: "notes", apps: local, pages: [], files: [], home: "").first?.kind == .web)
    }

    @Test func spotlightIsAskedForEverySpellingOnce() {
        #expect(SearchRank.spellings("notes") == ["notes"])
        #expect(SearchRank.spellings("isparta") == ["isparta", "ısparta"])
        #expect(SearchRank.spellings("İş") == ["İş", "is", "ıs"])
    }

    @Test func caseAccentsAndTheDotOfAnIMakeNoDifference() {
        let pairs = [("izin", "İzin formu.pdf"), ("iş", "İş Bankası"), ("is", "İş Bankası"), ("istanbul", "İstanbul"), ("muzik", "Müzik"),
                     ("MÜZİK", "müzik"), ("ısparta", "Isparta"), ("isparta", "Isparta"), ("igdir", "Iğdır"), ("cağrı", "ÇAĞRI")]
        for (typed, name) in pairs {
            let app = SearchResult(kind: .app, name: name, target: "/Applications/X.app")
            #expect(SearchRank.results(query: typed, apps: [app], pages: [], files: [], home: "").first?.name == name, "\(typed)")
            #expect(SearchRank.results(query: typed, apps: [], pages: [], files: ["/a/\(name)"], home: "").first?.name == name, "\(typed)")
            var c = ClipStore()
            c.add(ClipItem(kind: .text, text: "x \(name)"), maxItems: 10, maxImageBytes: 0)
            #expect(c.shown(.all, query: typed).count == 1, "\(typed)")
            let row = TaskRow(key: "/x", name: name, pids: [], cpu: 0, memory: 0, isApp: true)
            #expect(TaskLogic.find([row], typed).count == 1, "\(typed)")
        }
        #expect(SearchRank.results(query: "şarj", apps: apps, pages: [], files: [], home: "").count == 1, "what isn't there still isn't")
    }

    @Test func aSumIsAnsweredFirst() {
        let r = SearchRank.results(query: "200*15%", apps: apps, pages: [], files: [], home: "")
        #expect(r.first == SearchResult(kind: .answer, name: "30", target: "30"))
        #expect(r.count == 2)
    }

    @Test func nothingTypedFindsNothingAndThereIsAMost() {
        #expect(SearchRank.results(query: "  ", apps: apps, pages: [], files: [], home: "").isEmpty)
        let many = (0..<50).map { SearchResult(kind: .app, name: "Tool \($0)", target: "/Applications/Tool \($0).app") }
        #expect(SearchRank.results(query: "tool", apps: many, pages: [], files: [], home: "").count == SearchRank.most)
    }

    @Test func longFoldersLoseTheirMiddle() {
        #expect(SearchRank.shortFolder("/Users/x/Documents/Work/Reports/2026", home: "/Users/x") == "~/Documents/…/Reports/2026")
        #expect(SearchRank.shortFolder("/Users/x/Desktop", home: "/Users/x") == "~/Desktop")
        #expect(SearchRank.shortFolder("/Volumes/Disk", home: "/Users/x") == "/Volumes/Disk")
    }

    @Test func theWebSearchCarriesTheWords() {
        #expect(SearchRank.webURL("şarj & pil")?.absoluteString == "https://www.google.com/search?q=%C5%9Farj%20%26%20pil")
    }

    @Test func theLastOpenedComesFirstWithoutDoubles() {
        var list: [SearchResult] = []
        for a in apps { list = SearchRecents.adding(a, to: list) }
        list = SearchRecents.adding(apps[0], to: list)
        #expect(list.first == apps[0])
        #expect(list.count == apps.count)
        list = SearchRecents.adding(SearchResult(kind: .answer, name: "3", target: "3"), to: list)
        list = SearchRecents.adding(SearchResult(kind: .web, name: "x", target: "x"), to: list)
        #expect(list.count == apps.count)
        for i in 0..<20 { list = SearchRecents.adding(SearchResult(kind: .file, name: "f\(i)", target: "/f\(i)"), to: list) }
        #expect(list.count == SearchRecents.most)
        #expect(SearchRecents.existing(list) { $0 == "/f19" }.map(\.name) == ["f19"])
        let stick = SearchResult(kind: .file, name: "plan", target: "/Volumes/Stick/plan")
        #expect(SearchRecents.existing([stick]) { _ in false }.count == 1, "an unplugged disk brings its files back with it")
        #expect(SearchRecents.existing([stick]) { $0 == "/Volumes/Stick" }.isEmpty, "the disk is there and the file is not")
    }

    @Test func everySettingsPageHasBothAddresses() {
        #expect(Set(SettingsPages.all.map(\.name)).count == SettingsPages.all.count)
        for p in SettingsPages.all { #expect(!p.new.isEmpty && !p.old.isEmpty && p.new.hasPrefix("com.apple.")) }
    }
}

@Suite struct ShelfTests {
    @Test func newFilesGoFirstAndNoneTwice() {
        var s = Shelf()
        let got1 = s.add(["/a", "/b"])
        #expect(got1 == 2)
        let got2 = s.add(["/b", "/c", ""])
        #expect(got2 == 1)
        #expect(s.paths == ["/c", "/a", "/b"])
        #expect(s.dropMissing { $0 == "/b" })
        #expect(s.paths == ["/b"])
        #expect(!s.dropMissing { _ in true })
    }

    @Test func aFileOnADiskThatIsAwayStaysUntilTheDiskIsBackWithoutIt() {
        var s = Shelf(paths: ["/Volumes/Stick/plan.pdf", "/Volumes/Here/gone.txt", "/Volumes", "/gone.txt"])
        #expect(s.dropMissing { $0 == "/Volumes/Here" })
        #expect(s.paths == ["/Volumes/Stick/plan.pdf"])
        #expect(s.dropMissing { $0 == "/Volumes/Stick" })
        #expect(s.paths.isEmpty)
    }

    @Test func thereIsAMost() {
        var s = Shelf()
        let got3 = s.add((0..<100).map { "/f\($0)" })
        #expect(got3 == Shelf.most)
        let got4 = s.add(["/one-more"])
        #expect(got4 == 0)
    }
}

@Suite struct ClipStoreTests {
    func text(_ s: String, at: Int = 0) -> ClipItem { ClipItem(kind: ClipItem.isLink(s) ? .link : .text, text: s, atMs: at) }
    func image(_ name: String, bytes: Int) -> ClipItem { ClipItem(kind: .image, file: name, bytes: bytes, mark: name) }

    @Test func theNewestIsFirstAndACopyOfTheSameMovesUp() {
        var c = ClipStore()
        c.add(text("one"), maxItems: 10, maxImageBytes: 0)
        c.add(text("two"), maxItems: 10, maxImageBytes: 0)
        c.add(text("one", at: 5), maxItems: 10, maxImageBytes: 0)
        #expect(c.items.map(\.text) == ["one", "two"])
        #expect(c.items[0].atMs == 5)
        #expect(Set(c.items.map(\.id)).count == 2)
    }

    @Test func onlyUnpinnedOnesAreCapped() {
        var c = ClipStore()
        c.add(text("keep me"), maxItems: 3, maxImageBytes: 0)
        c.togglePin(c.items[0].id)
        for i in 0..<10 { c.add(text("t\(i)"), maxItems: 3, maxImageBytes: 0) }
        #expect(c.items.map(\.text) == ["t9", "t8", "t7", "keep me"])
        let got1 = c.clear()
        #expect(got1.isEmpty)
        #expect(c.items.map(\.text) == ["keep me"])
    }

    @Test func picturesGoWhenTheyTakeTooMuchRoom() {
        var c = ClipStore()
        let got2 = c.add(image("a.png", bytes: 600), maxItems: 10, maxImageBytes: 1000)
        #expect(got2.isEmpty)
        let got3 = c.add(image("b.png", bytes: 600), maxItems: 10, maxImageBytes: 1000)
        #expect(got3 == ["a.png"])
        #expect(c.files == ["b.png"])
        // The same picture again keeps the file it has; the new one is not needed.
        var again = image("c.png", bytes: 600)
        again.mark = "b.png"
        let got4 = c.add(again, maxItems: 10, maxImageBytes: 1000)
        #expect(got4 == ["c.png"])
        #expect(c.items.count == 1 && c.items[0].file == "b.png")
        let got5 = c.remove(c.items[0].id)
        #expect(got5 == "b.png")
    }

    @Test func aPinnedPictureStaysHoweverMuchRoomItTakes() {
        var c = ClipStore()
        c.add(image("a.png", bytes: 900), maxItems: 10, maxImageBytes: 1000)
        c.togglePin(c.items[0].id)
        let dropped = c.add(image("b.png", bytes: 600), maxItems: 10, maxImageBytes: 1000)
        #expect(dropped == ["b.png"] && c.files == ["a.png"])
        let none = c.trim(maxItems: 10, maxImageBytes: 100)
        #expect(none.isEmpty && c.files == ["a.png"])
    }

    @Test func tabsAndSearch() {
        var c = ClipStore()
        c.add(text("Hello world"), maxItems: 10, maxImageBytes: 9999)
        c.add(text("https://example.org/a?b=1"), maxItems: 10, maxImageBytes: 9999)
        c.add(image("p.png", bytes: 10), maxItems: 10, maxImageBytes: 9999)
        c.add(ClipItem(kind: .files, text: "/Users/x/report.pdf\n/Users/x/notes.txt"), maxItems: 10, maxImageBytes: 9999)
        c.add(ClipItem(kind: .text, text: "sealed-bytes-world", secret: true), maxItems: 10, maxImageBytes: 9999)
        #expect(c.shown(.all, query: "").count == 5)
        #expect(c.shown(.links, query: "").map(\.text) == ["https://example.org/a?b=1"])
        #expect(c.shown(.pictures, query: "").count == 1)
        #expect(c.shown(.files, query: "").first?.paths.count == 2)
        #expect(c.shown(.all, query: "WORLD").map(\.text) == ["Hello world"], "secret text is never searched")
        #expect(c.shown(.all, query: "report").count == 1)
        c.togglePin(c.items[0].id)
        #expect(c.shown(.pinned, query: "").count == 1)
    }

    @Test func whatALinkIs() {
        #expect(ClipItem.isLink("https://example.org/a?b=1"))
        #expect(ClipItem.isLink("  http://localhost:8080/x \n"))
        #expect(!ClipItem.isLink("see https://example.org"))
        #expect(!ClipItem.isLink("ftp://example.org"))
        #expect(!ClipItem.isLink("https://"))
    }

    @Test func aTextIsKeptOnceAndAnOlderHistoryThatHasItTwiceGoesOn() throws {
        // As it was written before: the text a second time, in `mark`.
        let old = Data(#"""
        {"items":[{"atMs":1,"bytes":0,"file":"","height":0,"id":7,"kind":"text","mark":"text:one","pinned":true,"secret":false,"text":"one","width":0},
                  {"atMs":1,"bytes":9,"file":"a.png","height":1,"id":6,"kind":"image","mark":"image:a.png","pinned":false,"secret":false,"text":"","width":1}],
         "lastID":7}
        """#.utf8)
        var c = try JSONDecoder().decode(ClipStore.self, from: old)
        c.add(text("one", at: 5), maxItems: 10, maxImageBytes: 99)
        c.add(image("b.png", bytes: 9), maxItems: 10, maxImageBytes: 99)
        #expect(c.items.map(\.text) == ["", "one", ""] && c.items[1].pinned && c.items[1].id == 7)
        let json = String(decoding: try JSONEncoder().encode(c), as: UTF8.self)
        #expect(json.components(separatedBy: "one").count == 2, "\(json)")
    }

    @Test func itSurvivesBeingWrittenAndRead() throws {
        var c = ClipStore()
        c.add(text("one"), maxItems: 10, maxImageBytes: 0)
        let back = try JSONDecoder().decode(ClipStore.self, from: JSONEncoder().encode(c))
        #expect(back == c)
        var d = back
        d.add(text("two"), maxItems: 10, maxImageBytes: 0)
        #expect(Set(d.items.map(\.id)).count == 2)
    }
}

@Suite struct CountdownTests {
    @Test func itRunsPausesAndEndsOnce() {
        var t = Countdown(minutes: 5)
        #expect(t.left(now: 0) == 300_000)
        t.start(now: 1000)
        #expect(t.left(now: 61_000) == 240_000)
        #expect(abs(t.progress(now: 61_000) - 0.2) < 0.0001)
        t.pause(now: 61_000)
        #expect(t.left(now: 999_000) == 240_000)
        t.start(now: 100_000)
        let early = t.tick(now: 339_999)
        #expect(!early)
        let ended = t.tick(now: 340_000)
        #expect(ended)
        let again = t.tick(now: 340_001)
        #expect(!again)
        #expect(t.state == .ended && t.left(now: 400_000) == 0)
        t.start(now: 500_000)
        #expect(t.state == .running && t.left(now: 500_000) == 300_000)
        t.reset()
        #expect(t.state == .idle)
    }

    @Test func itCanBeSetOnlyWhileStill() {
        var t = Countdown(minutes: 5)
        t.set(ms: 25 * 60_000)
        #expect(t.totalMs == 1_500_000)
        t.set(ms: 5)
        #expect(t.totalMs == 60_000)
        t.set(ms: Int.max / 4)
        #expect(t.totalMs == Countdown.longest)
        t.start(now: 0)
        t.set(ms: 60_000)
        #expect(t.totalMs == Countdown.longest)
    }

    @Test func theTimeIsShownRoundedUp() {
        #expect(Countdown.text(ms: 300_000) == "5:00")
        #expect(Countdown.text(ms: 299_001) == "5:00")
        #expect(Countdown.text(ms: 59_000) == "0:59")
        #expect(Countdown.text(ms: 3_723_000) == "1:02:03")
        #expect(Countdown.text(ms: 0) == "0:00")
    }
}

/// The row of apps the user picked, in Search.
@Suite struct TheRowOfApps {
    func app(_ name: String) -> SearchResult { SearchResult(kind: .app, name: name, target: "/Applications/\(name).app") }
    var full: [SearchResult] { (1...AppRow.most).map { app("App \($0)") } }

    @Test func anAppGoesInAtTheEndAndOutAgain() {
        let one = AppRow.toggling(app("Mail"), in: [app("Safari")]) { _ in true }
        #expect(one?.map(\.name) == ["Safari", "Mail"])
        #expect(AppRow.toggling(app("Safari"), in: one ?? []) { _ in true }?.map(\.name) == ["Mail"])
        let file = SearchResult(kind: .file, name: "notes.txt", target: "/notes.txt")
        #expect(AppRow.toggling(file, in: []) { _ in true } == nil, "only apps")
    }

    @Test func aFullRowTakesNoMoreUnlessOneIsGone() {
        #expect(AppRow.toggling(app("Mail"), in: full) { _ in true } == nil)
        #expect(AppRow.toggling(app("App 3"), in: full) { _ in true }?.count == AppRow.most - 1, "one can always be taken out")
        let next = AppRow.toggling(app("Mail"), in: full) { $0 != "/Applications/App 2.app" }
        #expect(next?.count == AppRow.most && next?.last?.name == "Mail" && next?.contains { $0.name == "App 2" } == false)
    }

    @Test func movingKeepsEveryAppAlsoTheOnesThatAreGoneForNow() {
        let list = ["A", "Gone", "B", "C"].map(app), shown = ["A", "B", "C"].map(app)
        #expect(AppRow.moving("/Applications/C.app", to: 0, in: list, shown: shown).map(\.name) == ["C", "A", "B", "Gone"])
        #expect(AppRow.moving("/Applications/A.app", to: 99, in: list, shown: shown).map(\.name) == ["B", "C", "A", "Gone"])
        #expect(AppRow.moving("/Applications/Nobody.app", to: 0, in: list, shown: shown) == list)
    }

    @Test func namesFollowTheMacsLanguage() {
        let now = [SearchResult(kind: .app, name: "Notlar", target: "/Applications/Notes.app")]
        #expect(AppRow.renamed([app("Notes"), app("Mail")], from: now).map(\.name) == ["Notlar", "Mail"])
    }

    @Test func pickingOffersAppsOnly() {
        let apps = ["Mail", "Maps", "Safari"].map(app)
        #expect(AppRow.choices(apps, query: " ") == apps)
        #expect(AppRow.choices(apps, query: "ma").map(\.name) == ["Mail", "Maps"], "no pages, no web, no sums")
        #expect(AppRow.choices(apps, query: "1+1").isEmpty)
    }
}

@Suite struct TodoStanding {
    @Test func countsWhatIsLeftForTodayWhatIsLateAndWhatWasTicked() {
        let zone = TimeZone(identifier: "Europe/Istanbul")!
        // 7 December 2026, 15:00.
        let day = Day(year: 2026, month: 12, day: 7).number * WallClock.dayMin, now = day + 15 * 60
        let ms = Int(WallClock.date(minutes: now, zone: zone).timeIntervalSince1970) * 1000
        func todo(_ id: Int, _ due: Int?, done: Bool = false, at: Int = 0) -> Todo {
            var t = Todo(id: id, text: "t", due: due, addedMs: at)
            t.done = done
            return t
        }
        let list = [todo(1, now + 60), todo(2, now), todo(3, now - 1), todo(4, day + WallClock.dayMin), todo(5, nil),
                    todo(6, now + 60, done: true, at: ms), todo(7, nil, done: true, at: ms - 24 * 3_600_000)]
        let s = Todos.standing(list, now: now, zone: zone)
        #expect((s.open, s.today, s.late, s.doneToday) == (5, 2, 1, 1))
        let none = Todos.standing([], now: now, zone: zone)
        #expect((none.open, none.today, none.late, none.doneToday) == (0, 0, 0, 0))
    }
}
