import Foundation
import Testing
@testable import ConduCore

/// A gate over folders of its own in the temporary folder.
func testGate(_ name: String = UUID().uuidString) -> (FileGate, URL) {
    let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-tests/\(name)")
    try? FileManager.default.removeItem(at: root)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let gate = FileGate(dataDir: root.appendingPathComponent("data"), tempDir: root.appendingPathComponent("tmp"),
                        home: root.appendingPathComponent("home"))
    return (gate, root)
}

/// A gate for a home where homes are, to ask what it would allow. Nothing is written there.
func homeGate() -> FileGate {
    let (gate, _) = testGate()
    return FileGate(dataDir: gate.dataDir, tempDir: gate.tempDir, home: URL(fileURLWithPath: "/Users/condu-nobody"))
}

@Suite struct FileGateTests {
    @Test func itsOwnFoldersAreAllowed() {
        let (gate, _) = testGate()
        #expect(gate.allows(gate.dataDir.appendingPathComponent("notes.json")))
        #expect(gate.allows(gate.dataDir.appendingPathComponent("clipboard/a/b.png")))
        #expect(gate.allows(gate.tempDir.appendingPathComponent("x.tmp")))
        #expect(gate.allows(gate.launchAgent))
    }

    @Test func systemPlacesAreRefused() {
        let (gate, _) = testGate()
        let system = [
            "/System/Library/CoreServices/x", "/Library/Preferences/com.apple.x.plist", "/usr/local/bin/x", "/bin/x",
            "/sbin/x", "/etc/hosts", "/private/etc/hosts", "/private/var/db/x", "/var/root/x", "/opt/homebrew/x",
            "/Applications/Safari.app/Contents/x", "/dev/null", "/",
        ]
        for path in system { #expect(!gate.allows(URL(fileURLWithPath: path)), "\(path)") }
    }

    @Test func otherAppsSettingsInTheLibraryAreRefused() {
        let gate = homeGate()
        let library = gate.home.appendingPathComponent("Library")
        for path in ["Preferences/com.apple.dock.plist", "LaunchAgents/other.plist", "Application Support/Other/x",
                     "Group Containers/group.com.apple.usernoted/db2/db"] {
            #expect(!gate.allows(library.appendingPathComponent(path)), "\(path)")
        }
        #expect(!gate.allows(gate.home), "the home folder itself is not a file to write")
        #expect(!gate.allows(gate.home.appendingPathComponent("Documents/report.pdf")), "nor is anything of the user's in it")
        #expect(!gate.allows(URL(fileURLWithPath: gate.dataDir.path + "2/x")), "not a folder that only starts alike")
    }

    @Test func aWayUpFromBehindALinkLeadsUpFromWhereTheLinkGoes() throws {
        let (gate, root) = testGate()
        let fm = FileManager.default
        let fonts = root.appendingPathComponent("home/Library/Fonts"), sub = gate.dataDir.appendingPathComponent("sub")
        for folder in [fonts, sub] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        try fm.createSymbolicLink(at: gate.dataDir.appendingPathComponent("link"), withDestinationURL: fonts)
        let out = URL(fileURLWithPath: gate.dataDir.path + "/link/../new.plist")
        #expect(!gate.allows(out))
        #expect(throws: FileGateError.self) { try gate.write("x", to: out) }
        #expect(throws: FileGateError.self) { try gate.makeDirectory(out) }
        #expect(try fm.contentsOfDirectory(atPath: root.appendingPathComponent("home/Library").path) == ["Fonts"])
        // The same behind a folder that isn't there: tidied up, the way leads through the link.
        let round = URL(fileURLWithPath: gate.dataDir.path + "/no/../link/f")
        #expect(!gate.allows(round))
        #expect(throws: FileGateError.self) { try gate.write("x", to: round) }
        #expect(try fm.contentsOfDirectory(atPath: fonts.path).isEmpty)
        // Without a link in between it is the folder it says, also when what is in between isn't there.
        for path in ["sub/../a", "sub/no/../../a", "no/../a"] { #expect(gate.allows(URL(fileURLWithPath: gate.dataDir.path + "/" + path)), "\(path)") }
    }

    @Test func aLinkOutOfTheDataFolderDoesNotOpenTheGate() throws {
        let (gate, root) = testGate()
        try FileManager.default.createDirectory(at: gate.dataDir, withIntermediateDirectories: true)
        let outside = root.appendingPathComponent("home/Library/Preferences")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let link = gate.dataDir.appendingPathComponent("escape")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        #expect(!gate.allows(link.appendingPathComponent("com.apple.dock.plist")))
        #expect(throws: FileGateError.self) { try gate.write("x", to: link.appendingPathComponent("a.plist")) }
        #expect(!FileManager.default.fileExists(atPath: outside.appendingPathComponent("a.plist").path))
        let theirs = outside.appendingPathComponent("theirs.plist")
        try "theirs".write(to: theirs, atomically: true, encoding: .utf8)
        #expect(throws: FileGateError.self) { try gate.remove(link.appendingPathComponent("theirs.plist")) }
        #expect(FileManager.default.fileExists(atPath: theirs.path))
    }

    /// The gate takes such a link for a file that isn't there yet; what keeps a write inside is that it
    /// replaces the link instead of following it, and that no folder is made through one.
    @Test func aLinkToWhatIsNotThereLeadsNowhereEither() throws {
        let (gate, root) = testGate()
        let fm = FileManager.default
        let outside = root.appendingPathComponent("home/Library/Preferences")
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        let source = gate.dataDir.appendingPathComponent("source"), file = gate.dataDir.appendingPathComponent("a.json")
        let folder = gate.dataDir.appendingPathComponent("sub"), inside = folder.appendingPathComponent("x")
        try gate.write("ours", to: source)
        try fm.createSymbolicLink(at: file, withDestinationURL: outside.appendingPathComponent("a.plist"))
        try fm.createSymbolicLink(at: folder, withDestinationURL: outside.appendingPathComponent("new"))
        #expect(throws: (any Error).self) { try gate.copy(source, to: file) }
        #expect(throws: (any Error).self) { try gate.move(source, to: file) }
        #expect(throws: (any Error).self) { try gate.write("x", to: inside) }
        #expect(throws: (any Error).self) { try gate.copy(source, to: inside) }
        #expect(throws: (any Error).self) { try gate.move(source, to: inside) }
        #expect(throws: (any Error).self) { try gate.makeDirectory(inside) }
        try gate.write("x", to: file)
        #expect(try fm.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType == .typeRegular, "the link is gone")
        #expect(try fm.contentsOfDirectory(atPath: outside.path).isEmpty)
    }

    @Test func dotsInAPathDoNotLeadOut() {
        let (gate, _) = testGate()
        let sneaky = URL(fileURLWithPath: gate.dataDir.path + "/../home/Library/Preferences/x.plist")
        #expect(!gate.allows(sneaky))
    }

    @Test func itsOwnBundleIsOnlyAllowedWhileUpdating() {
        let (gate, root) = testGate()
        let app = root.appendingPathComponent("home/Applications/Condu.app")
        #expect(!gate.allows(app.appendingPathComponent("Contents/MacOS/Condu")))
        gate.grantOwnBundle(app)
        #expect(gate.allows(app.appendingPathComponent("Contents/MacOS/Condu")))
        #expect(gate.allows(URL(fileURLWithPath: app.path + ".new")))
        #expect(!gate.allows(URL(fileURLWithPath: app.path + ".old")) && !gate.allows(URL(fileURLWithPath: app.path + "x")))
        gate.grantOwnBundle(nil)
        #expect(!gate.allows(app.appendingPathComponent("Contents/MacOS/Condu")))
    }

    @Test func writingMovingAndRemovingGoThroughTheGate() throws {
        let (gate, _) = testGate()
        let a = gate.dataDir.appendingPathComponent("sub/a.txt")
        try gate.write("hello", to: a)
        #expect(try String(contentsOf: a, encoding: .utf8) == "hello")
        let b = gate.dataDir.appendingPathComponent("b.txt")
        try gate.move(a, to: b)
        #expect(!FileManager.default.fileExists(atPath: a.path))
        try gate.remove(b)
        #expect(!FileManager.default.fileExists(atPath: b.path))
        try gate.remove(b)
        #expect(throws: FileGateError.self) { try gate.move(b, to: URL(fileURLWithPath: "/usr/local/x")) }
        #expect(throws: FileGateError.self) { try gate.remove(URL(fileURLWithPath: "/etc/hosts")) }
        #expect(throws: FileGateError.self) { try gate.makeDirectory(URL(fileURLWithPath: "/Library/Condu")) }
    }

    @Test func itsFoldersThemselvesAreNeverRemovedOrMoved() throws {
        let (gate, _) = testGate()
        let files = [gate.dataDir.appendingPathComponent("clipboard/a.png"), gate.tempDir.appendingPathComponent("x.tmp")]
        for (folder, other) in [(gate.dataDir, gate.tempDir), (gate.tempDir, gate.dataDir),
                                (gate.dataDir.appendingPathComponent("clipboard/.."), gate.tempDir)] {
            let changes: [() throws -> Void] = [{ try gate.remove(folder) }, { try gate.move(folder, to: other.appendingPathComponent("moved")) }]
            for change in changes {
                for file in files { try gate.write("ours", to: file) }
                #expect(throws: FileGateError.self, "\(folder.path)") { try change() }
                #expect(files.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }, "\(folder.path)")
            }
        }
    }

    @Test func twoOfItsOwnChangePlacesInOneStepAndNothingElseDoes() throws {
        let (gate, root) = testGate()
        let a = gate.dataDir.appendingPathComponent("a"), b = gate.dataDir.appendingPathComponent("b/inner.txt")
        try gate.write("file", to: a)
        try gate.write("folder", to: b)
        try gate.swap(a, b.deletingLastPathComponent())
        #expect(try String(contentsOf: gate.dataDir.appendingPathComponent("a/inner.txt"), encoding: .utf8) == "folder")
        #expect(try String(contentsOf: gate.dataDir.appendingPathComponent("b"), encoding: .utf8) == "file")
        let theirs = root.appendingPathComponent("home/Documents/theirs.txt")
        try FileManager.default.createDirectory(at: theirs.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "theirs".write(to: theirs, atomically: true, encoding: .utf8)
        #expect(throws: FileGateError.self) { try gate.swap(gate.dataDir.appendingPathComponent("b"), theirs) }
        #expect(throws: FileGateError.self) { try gate.swap(gate.dataDir, gate.tempDir) }
        #expect(throws: (any Error).self) { try gate.swap(gate.dataDir.appendingPathComponent("b"), gate.dataDir.appendingPathComponent("nothing")) }
        #expect(try String(contentsOf: theirs, encoding: .utf8) == "theirs")
    }

    @Test func aFreeNameNeverTakesOneThatIsThere() throws {
        let (gate, _) = testGate()
        try gate.write("1", to: gate.dataDir.appendingPathComponent("report.pdf"))
        try gate.write("2", to: gate.dataDir.appendingPathComponent("report 2.pdf"))
        #expect(FileGate.freeName(in: gate.dataDir, base: "report", ext: "pdf").lastPathComponent == "report 3.pdf")
        #expect(FileGate.freeName(in: gate.dataDir, base: "new", ext: "").lastPathComponent == "new")
    }
}

@Suite struct KeptTests {
    struct Note: Codable, Equatable {
        var text: String
    }

    @Test func whatIsSavedComesBack() {
        let (gate, _) = testGate()
        let kept = Kept<[Note]>("notes.json", gate: gate)
        #expect(kept.load([]) == [])
        #expect(kept.save([Note(text: "milk"), Note(text: "çay")]))
        #expect(kept.load([]) == [Note(text: "milk"), Note(text: "çay")])
    }

    @Test func aBrokenFileIsPutAsideNotLost() throws {
        let (gate, _) = testGate()
        let kept = Kept<[Note]>("notes.json", gate: gate)
        try gate.write("{ not json", to: kept.url)
        #expect(kept.load([Note(text: "fallback")]) == [Note(text: "fallback")])
        let bad = kept.url.appendingPathExtension("bad")
        #expect(try String(contentsOf: bad, encoding: .utf8) == "{ not json")
        #expect(!FileManager.default.fileExists(atPath: kept.url.path))
    }

    @Test func aFileThatCannotBeOpenedIsPutAsideTooAndNotWrittenOver() throws {
        let (gate, _) = testGate()
        let fm = FileManager.default
        let kept = Kept<[Note]>("notes.json", gate: gate), bad = kept.url.appendingPathExtension("bad")
        #expect(kept.save([Note(text: "milk")]))
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: kept.url.path)
        #expect(kept.load([]) == [])
        #expect(kept.save([Note(text: "new")]))
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: bad.path)
        #expect(try String(contentsOf: bad, encoding: .utf8).contains("milk"))
        #expect(kept.load([]) == [Note(text: "new")])
        // Once more: what was put aside first stays.
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: kept.url.path)
        #expect(kept.load([]) == [])
        #expect(try String(contentsOf: bad, encoding: .utf8).contains("milk"))
    }

    /// The texts are what the app wrote on 23 December 2026. If one no longer reads, users lose that file at the
    /// update: give the new field a default instead of changing the text.
    @Test func filesOfTodaysVersionStillRead() throws {
        func read<T: Decodable>(_ text: String) throws -> T { try JSONDecoder().decode(T.self, from: Data(text.utf8)) }
        #expect(try read(#"""
        [
          {
            "atMs" : 1796652300000,
            "id" : 3,
            "text" : "Shopping\nmilk"
          }
        ]
        """#) == [ConduCore.Note(id: 3, text: "Shopping\nmilk", atMs: 1_796_652_300_000)])
        #expect(try read(#"""
        [
          {
            "addedMs" : 1796652300000,
            "done" : false,
            "due" : 29944800,
            "id" : 1,
            "text" : "Pay rent"
          },
          {
            "addedMs" : 5,
            "done" : true,
            "id" : 2,
            "text" : "Buy milk"
          }
        ]
        """#) == [Todo(id: 1, text: "Pay rent", due: 29_944_800, addedMs: 1_796_652_300_000), Todo(id: 2, text: "Buy milk", done: true, addedMs: 5)])
        #expect(try read(#"""
        {
          "move" : true,
          "paths" : [
            "\/Users\/sam\/plan.pdf"
          ]
        }
        """#) == Shelf(paths: ["/Users/sam/plan.pdf"], move: true))
        var paused = Countdown(minutes: 5)
        paused.start(now: 1000)
        paused.pause(now: 61_000)
        #expect(try read(#"""
        {
          "endsAtMs" : 301000,
          "leftMs" : 240000,
          "state" : "paused",
          "totalMs" : 300000
        }
        """#) == paused)
        #expect(try read(#"""
        [
          {
            "colour" : 2,
            "link" : "sealed",
            "name" : "Work"
          }
        ]
        """#) == [KeptFeed(name: "Work", link: "sealed", colour: 2)])
        #expect(try read(#"""
        [
          {
            "detail" : "~\/Desktop",
            "kind" : "file",
            "name" : "plan.pdf",
            "target" : "\/Users\/sam\/Desktop\/plan.pdf"
          }
        ]
        """#) == [SearchResult(kind: .file, name: "plan.pdf", detail: "~/Desktop", target: "/Users/sam/Desktop/plan.pdf")])
        var log = ScreenLog()
        log.add(day: 100, FrontApp(name: "Notes", path: "/Applications/Notes.app"), ms: 5)
        log.addBehind(day: 100, "Mail", ms: 2)
        #expect(try read(#"""
        {
          "behind" : {
            "100" : {
              "Mail" : 2
            }
          },
          "days" : {
            "100" : {
              "Notes" : 5
            }
          },
          "paths" : {
            "Notes" : "\/Applications\/Notes.app"
          }
        }
        """#) == log)
        #expect(try read(#"""
        {
          "daily" : "OHR.X_1",
          "yours" : [
            {
              "clipping" : true,
              "path" : "\/Users\/sam\/own.jpg",
              "scaling" : 3,
              "screen" : "A"
            }
          ]
        }
        """#) == WallKept(yours: [DeskSlot(screen: "A", path: "/Users/sam/own.jpg", scaling: 3, clipping: true)], daily: "OHR.X_1"))
    }
}

@Suite struct I18nTests {
    @Test func aFileIsReadLineByLine() {
        let t = I18n.parse("# comment\nNotes\tNotlar\nNo tab here\n{} min\t{} dk\r\nEmpty\t\n")
        #expect(t == ["Notes": "Notlar", "{} min": "{} dk"])
    }

    @Test func valuesFillTheirPlacesInAnyOrder() {
        #expect(I18n.fill("{} of {}", ["3", "10"]) == "3 of 10")
        #expect(I18n.fill("{1} içinden {0}", ["3", "10"]) == "10 içinden 3")
        #expect(I18n.fill("no places", ["3"]) == "no places")
        #expect(I18n.fill("{} and {}", ["one"]) == "one and ")
        #expect(I18n.fill("{5}", ["x"]) == "")
        #expect(I18n.fill("{-1}", ["x"]) == "{-1}")
        #expect(I18n.fill("a {brace} stays", []) == "a {brace} stays")
    }

    @Test func textWithoutATranslationShowsInEnglish() {
        let i = I18n()
        i.use(.tr, entries: ["Notes": "Notlar"])
        #expect(i.text("Notes") == "Notlar")
        #expect(i.text("Something new") == "Something new")
    }

    @Test func theMacsLanguageIsMatched() {
        #expect(Lang.matching(["tr-TR", "en-US"]) == .tr)
        #expect(Lang.matching(["pt-PT"]) == .ptBR)
        #expect(Lang.matching(["zh-Hans-CN"]) == .zhCN)
        #expect(Lang.matching(["zh-Hant-TW", "ja-JP"]) == .ja)
        #expect(Lang.matching(["sv-SE"]) == .en)
        #expect(Lang.matching([]) == .en)
        #expect(Lang.from(code: "PT-br") == .ptBR)
        #expect(Lang.allCases.count == 12)
    }
}

@Suite struct DataFolder {
    let home = URL(fileURLWithPath: "/Users/condu-nobody")

    @Test func theUsualPlaceAndTemporaryFoldersAreFine() {
        #expect(FileGate.canHoldData(home.appendingPathComponent("Library/Application Support/Condu"), home: home))
        #expect(FileGate.canHoldData(URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-x/d"), home: home))
        #expect(FileGate.canHoldData(URL(fileURLWithPath: "/private/tmp/condu-x"), home: home))
        #expect(FileGate.canHoldData(home.appendingPathComponent("Documents/condu-data"), home: home))
    }

    @Test func systemPlacesAndOtherAppsFoldersAreNot() {
        for path in ["/", "/System/Library/x", "/Library/Preferences", "/usr/local/condu", "/etc", "/private/etc/x", "/private/var/db/x",
                     "/Applications/Condu.app/data", "/private/tmp", "/Users/condu-nobody", "/Users/condu-nobody/Library/Preferences",
                     "/Users/condu-nobody/Library/Application Support/Other"] {
            #expect(!FileGate.canHoldData(URL(fileURLWithPath: path), home: home), "\(path)")
        }
    }
}

/// Handing a finished result to the user (`deliver`): beside the original
/// or into a folder they chose, and never onto anything that is there.
@Suite struct FileGateDeliverTests {
    /// A gate, a folder "the user picked" outside its own places, and a way to make a result of ours.
    func made() -> (FileGate, URL, (String) -> URL) {
        let (gate, root) = testGate()
        let picked = root.appendingPathComponent("home/Pictures")
        try? FileManager.default.createDirectory(at: picked, withIntermediateDirectories: true)
        let result: (String) -> URL = { text in
            let work = try! gate.workFolder()
            let file = work.appendingPathComponent("out")
            try! gate.write(text, to: file)
            return file
        }
        return (gate, picked, result)
    }

    func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    @Test func aResultGetsANameNothingHasYet() throws {
        let (gate, picked, result) = made()
        let first = try gate.deliver(result("one"), to: picked, base: "report", ext: "pdf")
        let second = try gate.deliver(result("two"), to: picked, base: "report", ext: "pdf")
        let third = try gate.deliver(result("three"), to: picked, base: "report", ext: "pdf")
        #expect([first, second, third].map(\.lastPathComponent) == ["report.pdf", "report 2.pdf", "report 3.pdf"])
        #expect(text(first) == "one" && text(second) == "two" && text(third) == "three", "nothing was written over")
        #expect(!gate.allows(first), "handing something over opens no folder for anything else")
    }

    @Test func whatIsThereIsNeverReplacedWhateverItIs() throws {
        let (gate, picked, result) = made()
        let fm = FileManager.default
        try "the user's".write(to: picked.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        try fm.createDirectory(at: picked.appendingPathComponent("a 2.txt"), withIntermediateDirectories: true)
        // A link that leads nowhere, and one that leads to a file elsewhere: both are names that are taken.
        try fm.createSymbolicLink(atPath: picked.appendingPathComponent("a 3.txt").path, withDestinationPath: "/nowhere/at/all")
        let other = picked.deletingLastPathComponent().appendingPathComponent("other.txt")
        try "elsewhere".write(to: other, atomically: true, encoding: .utf8)
        try fm.createSymbolicLink(at: picked.appendingPathComponent("a 4.txt"), withDestinationURL: other)
        let to = try gate.deliver(result("new"), to: picked, base: "a", ext: "txt")
        #expect(to.lastPathComponent == "a 5.txt")
        #expect(text(picked.appendingPathComponent("a.txt")) == "the user's" && text(other) == "elsewhere")
    }

    @Test func aFolderOfResultsIsHandedOverWhole() throws {
        let (gate, picked, _) = made()
        let work = try gate.workFolder()
        let folder = work.appendingPathComponent("pages")
        try gate.write("1", to: folder.appendingPathComponent("report 1.png"))
        try gate.write("2", to: folder.appendingPathComponent("report 2.png"))
        try FileManager.default.createDirectory(at: picked.appendingPathComponent("report"), withIntermediateDirectories: true)
        let to = try gate.deliver(folder, to: picked, base: "report", ext: "")
        #expect(to.lastPathComponent == "report 2")
        #expect(try FileManager.default.contentsOfDirectory(atPath: to.path).sorted() == ["report 1.png", "report 2.png"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: picked.appendingPathComponent("report").path).isEmpty)
    }

    @Test func systemPlacesAndTheLibraryAreRefusedWhoeverPickedThem() throws {
        let (_, _, result) = made()
        let gate = homeGate()
        for path in ["/System/Library", "/Library/Preferences", "/usr/local/bin", "/etc", "/Applications/Safari.app/Contents", "/",
                     "/bin", "/sbin", "/dev", "/private/etc", "/Users/condu-nobody/Library/LaunchAgents",
                     "/Users/condu-nobody/Library/Preferences", "/private/var/db", "/opt/homebrew/bin"] {
            #expect(!gate.canDeliver(to: URL(fileURLWithPath: path)), "\(path)")
            #expect(throws: FileGateError.self) { try gate.deliver(result("x"), to: URL(fileURLWithPath: path), base: "a", ext: "txt") }
        }
        #expect(gate.canDeliver(to: URL(fileURLWithPath: "/Users/condu-nobody/Pictures/Screenshots")))
        #expect(gate.canDeliver(to: URL(fileURLWithPath: "/Volumes/Stick/photos")))
        // The home folder itself is nobody's place for results, but a file may land in it beside its original.
        #expect(gate.canDeliver(to: URL(fileURLWithPath: "/Users/condu-nobody")))
    }

    /// Only asks: the folders must be there for the disk to tell how they are really spelled. (On a disk that tells
    /// capital letters apart there is no such folder, and nothing to refuse.)
    @Test(.enabled(if: FileManager.default.fileExists(atPath: "/library")))
    func aSystemPlaceSpelledInOtherLettersIsRefusedToo() {
        let (temp, _, _) = made()
        let gate = FileGate(dataDir: temp.dataDir, tempDir: temp.tempDir, home: FileGate.realHome())
        for path in ["/library/Preferences", "/applications", "/USR/bin", gate.home.path + "/library/LaunchAgents"] {
            #expect(!gate.canDeliver(to: URL(fileURLWithPath: path)), "\(path)")
        }
    }

    @Test func aPickedFolderThatIsALinkToASystemPlaceIsRefused() throws {
        let (gate, picked, result) = made()
        let link = picked.appendingPathComponent("link"), file = result("kept")
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "/Library/Preferences")
        #expect(throws: FileGateError.self) { try gate.deliver(file, to: link, base: "condu-test", ext: "txt") }
        #expect(text(file) == "kept")
    }

    @Test func onlyWhatConduMadeItselfIsHandedOver() throws {
        let (gate, picked, _) = made()
        let users = picked.appendingPathComponent("theirs.txt")
        try "the user's".write(to: users, atomically: true, encoding: .utf8)
        // Somebody's own file is never moved, nor are Condu's whole folders.
        #expect(throws: FileGateError.self) { try gate.deliver(users, to: picked, base: "moved", ext: "txt") }
        #expect(throws: FileGateError.self) { try gate.deliver(gate.dataDir, to: picked, base: "data", ext: "") }
        #expect(throws: FileGateError.self) { try gate.deliver(gate.tempDir, to: picked, base: "tmp", ext: "") }
        #expect(text(users) == "the user's")
    }

    @Test func aMissingFolderIsMadeOnlyWhenAskedAndAFileIsNoFolder() throws {
        let (gate, picked, result) = made()
        let shots = picked.appendingPathComponent("Screenshots")
        #expect(throws: FileGateError.self) { try gate.deliver(result("x"), to: shots, base: "a", ext: "png") }
        let to = try gate.deliver(result("x"), to: shots, base: "a", ext: "png", create: true)
        #expect(to.path == shots.appendingPathComponent("a.png").path)
        #expect(throws: FileGateError.self) { try gate.deliver(result("y"), to: to, base: "b", ext: "png") }
    }

    @Test func aNameCannotLeaveItsFolderOrHide() throws {
        let (gate, picked, result) = made()
        #expect(FileGate.cleanName("../../etc/passwd") == "_.._etc_passwd")
        #expect(FileGate.cleanName(".hidden") == "hidden" && FileGate.cleanName("a:b\nc") == "a_b_c" && FileGate.cleanName(" . ") == "")
        let to = try gate.deliver(result("x"), to: picked, base: "../../outside", ext: "txt")
        #expect(to.deletingLastPathComponent().path == picked.path)
        #expect(throws: FileGateError.self) { try gate.deliver(result("x"), to: picked, base: "..", ext: "txt") }
    }

    @Test func aFolderThatCannotBeWrittenToSaysSoAndKeepsTheResult() throws {
        let (gate, picked, result) = made()
        let locked = picked.appendingPathComponent("locked")
        try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }
        let file = result("kept")
        #expect(throws: POSIXError.self) { try gate.deliver(file, to: locked, base: "a", ext: "txt") }
        #expect(text(file) == "kept")
    }

    @Test func workFoldersNobodyCameBackForAreSweptOnceTheyAreOld() throws {
        let (gate, _, _) = made()
        let old = try gate.workFolder(), fresh = try gate.workFolder()
        try gate.write("half a film", to: old.appendingPathComponent("result.mp4"))
        let other = gate.tempDir.appendingPathComponent("not-a-work-folder")
        try gate.makeDirectory(other)
        // Two days on, a job that is running keeps its folder if it is young; here both are old by then.
        #expect(gate.sweepWork(now: Date().addingTimeInterval(3600)) == 0)
        #expect(FileManager.default.fileExists(atPath: old.path))
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-3 * 24 * 3600)], ofItemAtPath: old.path)
        #expect(gate.sweepWork() == 1)
        #expect(!FileManager.default.fileExists(atPath: old.path))
        #expect(FileManager.default.fileExists(atPath: fresh.path) && FileManager.default.fileExists(atPath: other.path))
    }
}
