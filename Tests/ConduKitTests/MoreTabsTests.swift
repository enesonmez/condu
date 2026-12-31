import AppKit
import Carbon.HIToolbox
import Testing
@testable import ConduCore
@testable import ConduKit

// Stand-ins for the Mac: made-up apps, files, drives and a clipboard of our own.

final class FakeSources: SearchSources {
    var appList = ["Safari", "Notes", "Numbers", "Calculator", "Visual Studio Code", "Activity Monitor", "System Settings"].map {
        SearchResult(kind: .app, name: $0, target: "/Applications/\($0).app")
    }
    /// Under the home folder, so the list shows "~/Documents" as it would for the user.
    static let home = NSHomeDirectory()
    var fileList = ["\(home)/Documents/Notes from the trip.txt", "\(home)/Desktop/notes.pdf",
                    "\(home)/Documents/Work/Reports/2026/Quarterly notes and numbers for the whole team.xlsx", "\(home)/Pictures/Notebook"]
    var gone = Set<String>()
    var asked: [String] = []
    /// When set, the files of a search arrive when `arrive()` is called, as they do for real.
    var holdFiles = false
    private var arriving: (() -> Void)?

    func apps(_ done: @escaping ([SearchResult]) -> Void) { done(appList) }
    func files(_ query: String, _ done: @escaping ([String]) -> Void) {
        asked.append(query)
        let found = fileList.filter { ($0 as NSString).lastPathComponent.lowercased().contains(query.lowercased()) }
        if holdFiles { arriving = { done(found) } } else { done(found) }
    }
    func arrive() {
        arriving?()
        arriving = nil
    }
    func cancelFiles() {}
    /// Told of every path that is looked at on the disk.
    var looked: ((String) -> Void)?
    func exists(_ path: String) -> Bool {
        looked?(path)
        return !gone.contains(path)
    }
    func isFolder(_ path: String) -> Bool { !path.contains(".") }
    /// Made-up pictures for apps, when a test wants some.
    var icons: ((String) -> NSImage?)?
    func icon(_ path: String) -> NSImage? {
        looked?(path)
        return icons?(path)
    }
}

final class FakeBoard: Clipboard {
    var changeCount = 0
    var content: PasteboardContent?
    /// What `read` was asked for last: whether a picture's bytes were wanted.
    var askedForPictures: Bool?
    func read(pictures: Bool) -> PasteboardContent? {
        askedForPictures = pictures
        return content
    }
    func write(_ c: PasteboardContent) {
        content = c
        changeCount += 1
    }
    /// As if the user had copied this in another app.
    func copy(_ c: PasteboardContent) { write(c) }
}

final class FakeVolumes: VolumeSource {
    var list: [VolumeInfo] = [
        VolumeInfo(name: "Macintosh HD", path: "/", total: 494_384_795_648, free: 212_000_000_000, ejectable: false),
        VolumeInfo(name: "Backup of everything since 2019", path: "/Volumes/Backup", total: 2_000_000_000_000, free: 96_000_000_000, ejectable: true),
        VolumeInfo(name: "CAMERA", path: "/Volumes/CAMERA", total: 64_000_000_000, free: 51_000_000_000, ejectable: true),
    ]
    var ejected: [String] = []
    var ejectWorks = true
    var changed: (() -> Void)?
    private(set) var reads = 0
    func volumes() -> [VolumeInfo] {
        reads += 1
        return list
    }
    func watch(_ changed: @escaping () -> Void) { self.changed = changed }
    func unwatch() { changed = nil }
    func eject(_ path: String, _ done: @escaping (Bool) -> Void) {
        ejected.append(path)
        if ejectWorks { list.removeAll { $0.path == path } }
        done(ejectWorks)
    }
}

extension FakeHost {
    @discardableResult func fakeSources() -> FakeSources {
        let s = FakeSources()
        services.slots["search"] = s as SearchSources
        return s
    }

    @discardableResult func fakeBoard() -> FakeBoard {
        let b = FakeBoard()
        services.slots["pasteboard"] = b as Clipboard
        return b
    }

    @discardableResult func fakeVolumes() -> FakeVolumes {
        let v = FakeVolumes()
        services.slots["volumes"] = v as VolumeSource
        return v
    }
}

@Suite struct SearchTab {
    func made(_ host: FakeHost) -> (SearchPanel, FakeSources, FakeBoard) {
        let sources = host.fakeSources(), board = host.fakeBoard()
        let panel = SearchPanel(host: host)
        panel.opened()
        return (panel, sources, board)
    }

    func type(_ panel: SearchPanel, _ text: String) {
        panel.fieldChanged("search.q", text)
        panel.later.flush()
    }

    @Test func drawsEmptyWithResultsAndASum() {
        let host = FakeHost()
        let (panel, _, _) = made(host)
        let p = Draw.panel(panel, "search/empty")
        #expect(p?.fields.map(\.id) == ["search.q"])
        Draw.panel(panel, "search/empty-narrow", w: Draw.narrow.w)

        type(panel, "no")
        Draw.panel(panel, "search/results")
        Draw.panel(panel, "search/results-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "search/results-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        let names = panel.debugState()["results"] as? [String] ?? []
        #expect(names.first == "app:Notes")
        #expect(names.contains("page:Notifications"))
        #expect(names.contains("file") && names.contains("folder"))
        #expect(names.last == "web:no")

        type(panel, "(1200+350)*18%")
        Draw.panel(panel, "search/sum")
        #expect((panel.debugState()["results"] as? [String])?.first == "answer:279")
        // Its buttons are the results: the arrows go through them, and a click copies.
        let sum = Draw.panel(panel, "search/sum-narrow", w: Draw.narrow.w)
        #expect(panel.key(.down))
        Draw.panel(panel, "search/sum-web")
        #expect(Draw.click(panel, sum, "search.open:279") && host.services.pasteboard.read(pictures: false)?.text == "279")
    }

    @Test func arrowsMoveAndReturnOpens() {
        let host = FakeHost()
        let (panel, _, _) = made(host)
        type(panel, "calc")
        #expect(panel.key(.enter(command: false)))
        #expect(host.opened.map(\.path) == ["/Applications/Calculator.app"])
        #expect(host.collapses == 1)

        panel.opened()
        Draw.panel(panel, "search/recents")
        #expect((panel.debugState()["results"] as? [String]) == ["app:Calculator"], "what was opened is offered next time")
        let kept: [SearchResult] = host.kept("search.json", [])
        #expect(kept.map(\.name) == ["Calculator"])

        type(panel, "notes")
        _ = panel.key(.down)
        _ = panel.key(.down)
        #expect(panel.debugState()["selected"] as? Int == 2)
        _ = panel.key(.up)
        Draw.panel(panel, "search/second-picked")
        #expect(panel.key(.enter(command: true)))
        #expect(host.revealed.count + host.opened.count == 2)
    }

    @Test func theSelectedRowIsAlwaysInSight() throws {
        let host = FakeHost()
        host.keep("search.json", (1...9).map { SearchResult(kind: .app, name: "App \($0)", target: "/Applications/App \($0).app") })
        let (panel, _, _) = made(host)
        func check(_ what: String, h: Double = Draw.usual.h) throws {
            for step in 1...10 {
                Draw.panel(panel, "search/scratch", h: h)
                #expect(panel.key(.down))
                let p = Draw.panel(panel, "search/\(what)", h: h)
                let at = panel.debugState()["selected"] as? Int ?? -1
                // (What is pressed is cut to the list: a whole one is in sight.)
                let all = p?.hits.regions.filter { $0.action.id == "search.open" }.map(\.rect) ?? []
                let row = try #require(p?.hits.region(for: Action("search.open", panel.target(at) ?? ""))?.rect, "\(what) \(step): row \(at) is not drawn")
                #expect(row.h >= (all.map(\.h).max() ?? 99) - 0.5, "\(what) \(step): row \(at) is cut")
            }
        }
        try check("down-recents")
        type(panel, "no")
        try check("down-low", h: 150)
        panel.act(Action("search.pick"))
        try check("down-picking")
    }

    @Test func aFileIsShownInTheFinderWithCommandReturn() {
        let host = FakeHost()
        let (panel, _, _) = made(host)
        type(panel, "trip")
        #expect((panel.debugState()["results"] as? [String]) == ["file", "web:trip"])
        #expect(panel.key(.enter(command: true)))
        #expect(host.revealed.map(\.lastPathComponent) == ["Notes from the trip.txt"])
        #expect(host.opened.isEmpty)
    }

    @Test func pagesTheWebAndAnswers() {
        let host = FakeHost()
        let (panel, _, board) = made(host)
        type(panel, "bluetooth")
        #expect(Draw.click(panel, Draw.panel(panel, "search/scratch"), "search.open:x-apple.systempreferences:com.apple.BluetoothSettings"))
        #expect(host.opened.last?.absoluteString.hasPrefix("x-apple.systempreferences:com.apple.") == true)

        panel.opened()
        type(panel, "how tall is a giraffe")
        panel.fieldCommitted("search.q", "how tall is a giraffe")
        #expect(host.opened.last?.absoluteString == "https://www.google.com/search?q=how%20tall%20is%20a%20giraffe")
        let none = Draw.panel(panel, "search/none")
        Draw.panel(panel, "search/none-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, none, "search.open:how tall is a giraffe"))

        panel.opened()
        type(panel, "12*12")
        panel.fieldCommitted("search.q", "12*12")
        #expect(board.content?.text == "144")
        #expect(host.collapses == 4 && host.popups.map(\.title) == ["Copied"], "the island closes and says why")
        let kept: [SearchResult] = host.kept("search.json", [])
        #expect(kept.map(\.kind) == [.page], "answers and web searches are not listed as opened")
    }

    @Test func filesAreNotAskedForWhenSwitchedOffOrForASum() {
        let host = FakeHost(config: "[search]\nfiles = false\n")
        let (panel, sources, _) = made(host)
        type(panel, "notes")
        #expect(sources.asked.isEmpty)
        let on = FakeHost()
        let (second, asked, _) = made(on)
        type(second, "n")
        type(second, "2+2")
        #expect(asked.asked.isEmpty)
        type(second, "notes")
        #expect(asked.asked == ["notes"])
    }

    /// Nothing is looked for: the question is only made. Spotlight throws at one it doesn't take, and that ends the tests.
    @Test func theQuestionToSpotlightIsOneItTakes() throws {
        for text in ["notes", "isparta", "read me", "İş raporu"] {
            let query = NSMetadataQuery()
            query.predicate = try #require(MacSearchSources.named(text))
            query.searchScopes = [NSMetadataQueryUserHomeScope]
        }
        #expect(MacSearchSources.named("  ") == nil)
    }

    @Test func theSelectedResultStaysSelectedWhenFilesArriveLater() {
        let host = FakeHost()
        let sources = host.fakeSources()
        sources.appList += [SearchResult(kind: .app, name: "Notesnook", target: "/Applications/Notesnook.app")]
        sources.fileList = ["\(FakeSources.home)/Desktop/notes.txt"]
        sources.holdFiles = true
        let panel = SearchPanel(host: host)
        panel.opened()
        type(panel, "notes")
        #expect(panel.key(.down))
        let before = panel.debugState()["results"] as? [String]
        #expect(before?[1] == "app:Notesnook")
        // While the files are still being looked for, nothing says that there are none.
        func drawn() -> [String] { TextWork.count { Draw.panel(panel, "search/still-looking") }.drawn }
        type(panel, "zebra")
        #expect(!drawn().contains("Not on this Mac"))
        type(panel, "notes")
        #expect(panel.key(.down))
        sources.arrive()
        let after = panel.debugState()["results"] as? [String]
        #expect(after?.firstIndex(of: "file") == 1, "the file lands above the app that was selected")
        #expect(panel.key(.enter(command: false)))
        #expect(host.opened.map(\.path) == ["/Applications/Notesnook.app"])
    }

    @Test func aClickOpensTheRowItBeganOnWhenFilesArriveMeanwhile() throws {
        let host = FakeHost()
        let sources = host.fakeSources()
        sources.appList += [SearchResult(kind: .app, name: "Notesnook", target: "/Applications/Notesnook.app")]
        sources.fileList = ["\(FakeSources.home)/Desktop/notes.txt"]
        sources.holdFiles = true
        let panel = SearchPanel(host: host)
        panel.opened()
        type(panel, "notes")
        let p = Draw.panel(panel, "search/scratch")
        let rows = p?.hits.regions.filter { $0.action.id == "search.open" } ?? []
        let second = try #require(rows.count > 1 ? rows[1] : nil)
        func send(_ phase: Press.Phase) {
            panel.press(Press(action: second.action, phase: phase, x: second.rect.midX, y: second.rect.midY, rect: second.rect))
        }
        send(.down)
        sources.arrive()
        #expect((panel.debugState()["results"] as? [String])?[1] == "file", "the file took the place under the pointer")
        send(.up)
        #expect(host.opened.map(\.path) == ["/Applications/Notesnook.app"])
    }

    @Test func aTopRowStaysTheTopRowWhenFilesArriveLater() {
        let host = FakeHost()
        let sources = host.fakeSources()
        sources.fileList = ["\(FakeSources.home)/Desktop/notes.txt"]
        sources.holdFiles = true
        let panel = SearchPanel(host: host)
        panel.opened()
        type(panel, "notes")
        sources.arrive()
        #expect(panel.key(.enter(command: false)))
        #expect(host.opened.map(\.path) == ["/Applications/Notes.app"])
    }

    @Test func whatIsGoneLeavesTheRecents() {
        let host = FakeHost()
        host.keep("search.json", [SearchResult(kind: .app, name: "Old App", target: "/Applications/Old App.app"),
                                  SearchResult(kind: .page, name: "Sound", target: "x-apple.systempreferences:com.apple.Sound-Settings.extension")])
        let sources = host.fakeSources()
        sources.gone = ["/Applications/Old App.app"]
        let panel = SearchPanel(host: host)
        panel.opened()
        #expect((panel.debugState()["results"] as? [String]) == ["page:Sound"])
    }

    @Test func aFileOfAnUnpluggedDiskIsKeptInTheRecentsButNotShown() {
        let host = FakeHost()
        let stick = SearchResult(kind: .file, name: "plan.txt", target: "/Volumes/Stick/plan.txt")
        host.keep("search.json", [stick, SearchResult(kind: .file, name: "old.txt", target: "/Users/me/old.txt")])
        let sources = host.fakeSources()
        sources.gone = ["/Volumes/Stick", "/Volumes/Stick/plan.txt", "/Users/me/old.txt"]
        let panel = SearchPanel(host: host)
        panel.opened()
        #expect((panel.debugState()["results"] as? [String]) == [])
        type(panel, "calc")
        #expect(panel.key(.enter(command: false)))
        let kept: [SearchResult] = host.kept("search.json", [])
        #expect(kept.map(\.name) == ["Calculator", "plan.txt"], "what is really gone is dropped, what is on the stick stays")
        sources.gone = []
        panel.opened()
        #expect((panel.debugState()["results"] as? [String])?.count == 2, "the disk is back, so is its file")
    }

    @Test func hotKeysAreReadAndShown() {
        // The key's number and Carbon's bits: ⌘ 256, ⇧ 512, ⌥ 2048, ⌃ 4096.
        for (text, key, held) in [("alt+space", 49, 2048), ("ctrl+shift+4", 21, 4608), ("Cmd + Option + K", 40, 2304)] as [(String, UInt32, UInt32)] {
            let read = Hotkeys.parse(text, layout: nil)
            #expect(read?.key == key && read?.modifiers == held, "\(text)")
        }
        #expect(Hotkeys.parse("cmd+a+b") == nil)
        #expect(Hotkeys.parse("space") == nil, "a key alone would be taken from every app")
        #expect(Hotkeys.parse("alt+") == nil)
        #expect(Hotkeys.parse("hyper+k") == nil)
        #expect(Hotkeys.parse("") == nil)
        #expect(Hotkeys.shown("alt+space") == "⌥Space")
        #expect(Hotkeys.shown("ctrl+shift+4") == "⌃⇧4")
        #expect(Hotkeys.shown("cmd+k") == "⌘K")
    }

    @Test func whatIsPressedIsWrittenAsItIsReadBack() {
        #expect(Hotkeys.caps("ctrl+shift+4") == ["⌃", "⇧", "4"] && Hotkeys.caps("") == [])
        for combo in ["alt+space", "ctrl+shift+4", "ctrl+alt+shift+cmd+k", "alt+f5", "ctrl+return", "alt+tab"] {
            let (key, held) = Hotkeys.parse(combo, layout: nil)!
            var flags: NSEvent.ModifierFlags = []
            for (bit, flag) in [(256, .command), (512, .shift), (2048, .option), (4096, .control)] as [(UInt32, NSEvent.ModifierFlags)] where held & bit != 0 { flags.insert(flag) }
            // (An F key and an arrow come with a flag of their own.)
            #expect(Hotkeys.pressed(UInt16(key), flags.union(.function), layout: nil) == .combo(combo))
        }
        #expect(Hotkeys.pressed(53, [], layout: nil) == .cancel && Hotkeys.pressed(51, [], layout: nil) == .none)
        #expect(Hotkeys.pressed(53, .option, layout: nil) == .combo("alt+escape"))
    }

    /// A letter is the key that has it in the user's own keyboard layout. (macOS' layouts are only read, none is switched to.)
    @Test func aLetterMeansTheKeyThatHasItOnTheUsersKeyboard() throws {
        func layout(_ name: String) throws -> Data {
            let wanted = [kTISPropertyInputSourceID as String: "com.apple.keylayout.\(name)"] as CFDictionary
            let found = try #require(TISCreateInputSourceList(wanted, true)?.takeRetainedValue() as? [TISInputSource]).first
            let table = try #require(TISGetInputSourceProperty(try #require(found), kTISPropertyUnicodeKeyLayoutData))
            return Unmanaged<CFData>.fromOpaque(table).takeUnretainedValue() as Data
        }
        func key(_ letter: String, _ name: String) throws -> UInt32? { Hotkeys.parse("cmd+shift+\(letter)", layout: try layout(name))?.key }
        #expect(try key("z", "German") == Hotkeys.keyCodes["y"] && key("y", "German") == Hotkeys.keyCodes["z"])
        #expect(try key("a", "French") == Hotkeys.keyCodes["q"])
        // On a Turkish keyboard "i" has a key of its own beside the one with "ı".
        #expect(try key("i", "Turkish-QWERTY-PC") == UInt32(kVK_ANSI_Quote))
        for c in "abcdefghijklmnopqrstuvwxyz" { #expect(try key(String(c), "US") == Hotkeys.keyCodes[String(c)], "\(c)") }
        // A Dvorak that is a QWERTY as long as ⌘ is held.
        #expect(try key("k", "DVORAK-QWERTYCMD") == Hotkeys.keyCodes["k"] && Hotkeys.parse("alt+k", layout: layout("DVORAK-QWERTYCMD"))?.key != Hotkeys.keyCodes["k"])
        // Digits lie where they lie, also where they need Shift; and a layout without the letter leaves the American key.
        #expect(try key("4", "French") == Hotkeys.keyCodes["4"] && key("k", "Russian") == Hotkeys.keyCodes["k"])
        #expect(Hotkeys.parse("cmd+z", layout: nil)?.key == Hotkeys.keyCodes["z"])
        #expect(Hotkeys.currentLayout != nil)
    }

    /// Really asked of macOS, by a second program too, for a combination nobody uses (⌃⌥⇧⌘F12). No key is pressed.
    @Test func aKeyOfCondusIsNotGivenToAnotherAppAsWell() throws {
        /// What macOS answers another program that wants the combination for itself, which it then keeps until `done`.
        func elsewhere(_ done: Bool = true) throws -> (answer: String, program: Process) {
            let program = Process(), out = Pipe(), hold = Pipe()
            program.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            program.arguments = ["-I", "-c", """
            import ctypes, sys
            carbon = ctypes.CDLL("/System/Library/Frameworks/Carbon.framework/Carbon")
            carbon.GetEventDispatcherTarget.restype = ctypes.c_void_p
            class ID(ctypes.Structure): _fields_ = [("signature", ctypes.c_uint32), ("id", ctypes.c_uint32)]
            ref = ctypes.c_void_p()
            print(carbon.RegisterEventHotKey(\(kVK_F12), \(controlKey | optionKey | shiftKey | cmdKey), ID(1, 1),
                ctypes.c_void_p(carbon.GetEventDispatcherTarget()), \(kEventHotKeyExclusive), ctypes.byref(ref)), flush=True)
            sys.stdin.read()
            """]
            (program.standardOutput, program.standardInput) = (out, hold)
            try program.run()
            let answer = String(decoding: out.fileHandleForReading.availableData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if done {
                try hold.fileHandleForWriting.close()
                program.waitUntilExit()
            }
            return (answer, program)
        }
        let keys = Hotkeys(), combo = "ctrl+alt+shift+cmd+f12"
        defer { keys.removeAll() }
        #expect(keys.set("test", combo) {})
        #expect(try elsewhere().answer == "\(eventHotKeyExistsErr)", "a key two apps hear opens both")
        #expect(keys.set("test", "") {})
        // The other way round Condu hears of it, and can say so.
        let other = try elsewhere(false)
        #expect(other.answer == "0" && !keys.set("test", combo) {} && !keys.free(combo))
        other.program.terminate()
        other.program.waitUntilExit()
        #expect(keys.free(combo) && keys.set("test", combo) {}, "free again, and asking didn't keep it")
    }

    /// No key is really taken: `take` stands in for macOS, which gives a combination to one asker at a time.
    @Test func aRefusedKeyIsTriedAgainAndTwoKeysCanChangePlaces() {
        var held: [String: String] = [:], elsewhere: Set<String> = [], said: [String] = []
        func sync(_ search: String, _ shot: String) {
            let cfg = Config.parse("[search]\nhotkey = \"\(search)\"\n[screenshots]\nhotkey = \"\(shot)\"\n").0
            AppServices.syncHotkeys(cfg, show: { said.append($0.title) }, take: { name, combo in
                held[name] = nil
                guard !combo.isEmpty else { return true }
                guard !elsewhere.contains(combo), !held.values.contains(combo) else { return false }
                held[name] = combo
                return true
            })
        }
        defer { sync("", "") }
        sync("alt+space", "ctrl+shift+4")
        #expect(held == ["search": "alt+space", "screenshot": "ctrl+shift+4"] && said.isEmpty)
        // Condu itself holds it for the screenshot; said once, however often the settings change.
        sync("ctrl+shift+4", "ctrl+shift+4")
        sync("ctrl+shift+4", "ctrl+shift+4")
        #expect(held == ["screenshot": "ctrl+shift+4"] && said == ["The Search key doesn't work"])
        // Then the screenshot gets another key, and it is free.
        sync("ctrl+shift+4", "ctrl+shift+5")
        #expect(held == ["search": "ctrl+shift+4", "screenshot": "ctrl+shift+5"] && said.count == 1)
        // Both in one edit of the file, in whichever order they come.
        for _ in 0..<4 {
            sync("ctrl+shift+5", "ctrl+shift+4")
            #expect(held == ["search": "ctrl+shift+5", "screenshot": "ctrl+shift+4"])
            sync("ctrl+shift+4", "ctrl+shift+5")
            #expect(held == ["search": "ctrl+shift+4", "screenshot": "ctrl+shift+5"])
        }
        #expect(said.count == 1)
        // Another app had it and has quit.
        elsewhere = ["cmd+k"]
        sync("cmd+k", "ctrl+shift+5")
        #expect(held["search"] == nil && said.count == 2)
        elsewhere = []
        sync("cmd+k", "ctrl+shift+5")
        #expect(held["search"] == "cmd+k" && said.count == 2)
    }
}

@Suite struct AITab {
    @Test func drawsTheAssistants() {
        let host = FakeHost()
        let panel = AIPanel(host: host)
        panel.opened()
        let p = Draw.panel(panel, "ai/all")
        Draw.panel(panel, "ai/all-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "ai/all-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        #expect(p?.hits.regions.filter { $0.action.id == "ai.open" }.count == 14)
    }

    @Test func onlyTheWantedOnesAndTheUsersOwn() {
        let host = FakeHost(config: """
        [ai]
        show = ["claude", "chatgpt", "gemini"]
        [[ai.apps]]
        name = "My own assistant with a very long name indeed"
        target = "https://assistant.example.org/chat"
        [[ai.apps]]
        name = "Finder as a stand-in"
        target = "/System/Library/CoreServices/Finder.app"
        [[ai.apps]]
        name = "Not there"
        target = "/Applications/No Such Assistant.app"
        [[ai.apps]]
        name = "Not an address"
        target = "assistant.example.org"
        """)
        host.fakeSources().gone = ["/Applications/No Such Assistant.app"]
        let panel = AIPanel(host: host)
        panel.opened()
        let p = Draw.panel(panel, "ai/some")
        Draw.panel(panel, "ai/some-narrow", w: Draw.narrow.w)
        #expect(panel.debugState()["tiles"] as? [String] == ["ChatGPT", "Claude", "Gemini", "My own assistant with a", "Finder as a stand-in"])
        #expect(Draw.click(panel, p, "ai.open:1"))
        #expect(host.opened.map(\.absoluteString) == ["https://claude.ai/"])
        #expect(host.collapses == 1)
        panel.act(Action("ai.open", "4"))
        #expect(host.opened.last?.path == "/System/Library/CoreServices/Finder.app")
    }

    @Test func thereIsRoomForTheMostAndForNone() {
        var text = "[ai]\n"
        for i in 0..<12 { text += "[[ai.apps]]\nname = \"Site \(i)\"\ntarget = \"https://s\(i).example.org/\"\n" }
        let host = FakeHost(config: text)
        let panel = AIPanel(host: host)
        let p = Draw.panel(panel, "ai/most")
        Draw.panel(panel, "ai/most-narrow", w: Draw.narrow.w)
        #expect(p?.hits.regions.filter { $0.action.id == "ai.open" }.count == AILinks.most)
    }

    @Test func everyBuiltInLinkHasItsLogo() {
        #expect(Set(AILinks.all.map(\.id)).count == AILinks.all.count)
        for link in AILinks.all {
            #expect(URL(string: link.url)?.scheme == "https", "\(link.id)")
            #expect(SVGIcon.brand(link.brand) != nil, "no picture for \(link.brand)")
        }
    }
}

@Suite struct SVGPictures {
    @Test func pathsAreReadAsSVGWritesThem() throws {
        let square = try #require(SVGPath.parse("M0 0h10v10H0z"))
        #expect(square.boundingBox == CGRect(x: 0, y: 0, width: 10, height: 10))
        // Numbers run together: "1.5.5" is two, "0-1" is two, flags of an arc need no space.
        let packed = try #require(SVGPath.parse("M1.5.5l0-1a5 5 0 1110 0"))
        #expect(abs(packed.currentPoint.x - 11.5) < 0.001 && abs(packed.currentPoint.y + 0.5) < 0.001)
        let circle = try #require(SVGPath.parse("M0 5a5 5 0 1 0 10 0a5 5 0 1 0 -10 0Z"))
        let box = circle.boundingBoxOfPath
        #expect(abs(box.width - 10) < 0.01 && abs(box.height - 10) < 0.01)
        let curves = try #require(SVGPath.parse("M0 0C1 2 3 4 5 6S9 10 11 12Q13 14 15 16T19 20V1H2"))
        #expect(curves.currentPoint == CGPoint(x: 2, y: 1))
        #expect(SVGPath.parse("") == nil)
        #expect(SVGPath.parse("12 13") == nil)
        #expect(SVGPath.parse("M0 0 L") == nil)
        #expect(SVGPath.parse("M0 0 J 4") == nil)
    }

    @Test func aPictureIsDrawnInItsColours() throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><defs><linearGradient id="g" x1="0" y1="0" x2="24" y2="0" gradientUnits="userSpaceOnUse">
        <stop offset="0" stop-color="#f00"/><stop offset="100%" stop-color="#0000ff"/></linearGradient></defs>
        <rect width="24" height="12" fill="url(#g)"/><circle cx="6" cy="18" r="5"/><path d="M14 13h8v10h-8z" fill="#00ff00"/></svg>
        """
        let icon = try #require(SVGIcon(svg: svg))
        let ink = RGBA(255, 255, 255)
        let image = try #require(Draw.picture("svg/made-up", w: 24, h: 24, theme: Theme()) { p in
            icon.draw(p.ctx, in: Rect(x: 0, y: 0, w: 24, h: 24), ink: ink)
        })
        func pixel(_ x: Int, _ y: Int) -> (Int, Int, Int) {
            let data = image.dataProvider!.data! as Data
            let scale = image.width / 24
            let i = (y * scale + scale / 2) * image.bytesPerRow + (x * scale + scale / 2) * 4
            // BGRA or RGBA: find by the picture's own order.
            let little = image.bitmapInfo.contains(.byteOrder32Little)
            return little ? (Int(data[i + 2]), Int(data[i + 1]), Int(data[i])) : (Int(data[i]), Int(data[i + 1]), Int(data[i + 2]))
        }
        let left = pixel(1, 5), right = pixel(22, 5)
        #expect(left.0 > 200 && left.2 < 60, "the gradient starts red: \(left)")
        #expect(right.2 > 200 && right.0 < 60, "and ends blue: \(right)")
        let dot = pixel(6, 18)
        #expect(dot.0 > 240 && dot.1 > 240 && dot.2 > 240, "no colour of its own: the ink")
        let green = pixel(18, 18)
        #expect(green.1 > 240 && green.0 < 20)
        #expect(SVGIcon(svg: "not a picture") == nil)
        #expect(SVGIcon(svg: "<svg viewBox=\"0 0 1 1\"></svg>") == nil)
    }

    @Test func everyBrandPictureThatComesWithTheAppIsRead() throws {
        let folder = try #require(AppResources.url("brands"))
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".svg") }
        #expect(names.count >= 14)
        let theme = Theme()
        let cell = 44.0
        let columns = 8
        let rows = (names.count + columns - 1) / columns
        Draw.picture("svg/brands", w: cell * Double(columns), h: cell * Double(rows), theme: theme) { p in
            p.fill(Rect(x: 0, y: 0, w: cell * Double(columns), h: cell * Double(rows)), RGBA(24, 24, 28))
            for (i, file) in names.sorted().enumerated() {
                let name = String(file.dropLast(4))
                let r = Rect(x: cell * Double(i % columns) + 6, y: cell * Double(i / columns) + 6, w: cell - 12, h: cell - 12)
                #expect(p.brand(name, in: r), "\(name) can't be read")
            }
        }
    }
}

@Suite struct ShelfTab {
    /// Real (empty) files in the test's own folder, with made-up names.
    func files(_ host: FakeHost, _ names: [String]) -> [URL] {
        let dir = host.root.appendingPathComponent("files")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return names.map {
            let url = dir.appendingPathComponent($0)
            FileManager.default.createFile(atPath: url.path, contents: Data("x".utf8))
            return url
        }
    }

    @Test func drawsEmptyAndWithFiles() {
        let host = FakeHost()
        let panel = ShelfPanel(host: host)
        panel.opened()
        Draw.panel(panel, "shelf/empty")
        Draw.panel(panel, "shelf/empty-narrow", w: Draw.narrow.w)

        // For the pictures in the documents: no overlong name.
        let shown = FakeHost()
        let tidy = ShelfPanel(host: shown)
        tidy.opened()
        tidy.dropped(files(shown, ["Budget 2026.xlsx", "holiday.jpg", "Contract.pdf", "notes.txt", "song.m4a",
                                   "archive.zip", "talk.key", "plan.rtf", "logo.png", "clip.mov"]))
        Draw.panel(tidy, "shelf/tidy")

        let urls = files(host, ["Budget 2026.xlsx", "holiday.jpg", "A contract with a very long name that goes on and on (final, signed).zip",
                                "notes.txt", "song.m4a", "archive.zip", "talk.key", "plan.rtf", "logo.png", "clip.mov", "data.csv", "fonts.ttf"])
        #expect(panel.accepts(urls))
        #expect(!panel.accepts([URL(string: "https://example.org")!]))
        panel.dropped(urls)
        let p = Draw.panel(panel, "shelf/files")
        Draw.panel(panel, "shelf/files-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "shelf/files-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        // The one under the pointer is named at the left. While files are held over the island it says where they go.
        Painter.picture(width: Draw.usual.w, height: Draw.usual.h, theme: host.theme) { q in
            q.hovered = Action("shelf.item", urls[2].path)
            let drawn = TextWork.count { panel.draw(q, Rect(x: 0, y: 0, w: Draw.usual.w, h: Draw.usual.h)) }.drawn
            #expect(drawn.filter { $0 == urls[2].lastPathComponent }.count == 2)
        }
        panel.filesHeld = true
        #expect(Draw.panel(panel, "shelf/held-over")?.edge?.value == 1)
        panel.filesHeld = false
        #expect(panel.debugState()["count"] as? Int == 12)
        #expect(p?.hits.region(for: Action("shelf.item", urls[0].path))?.draggable == true)
        let kept: Shelf = host.kept("shelf.json", Shelf())
        #expect(kept.paths.count == 12 && !kept.move)
    }

    @Test func theSameFileIsNotShelvedTwiceAndCanBeTakenOff() {
        let host = FakeHost()
        let panel = ShelfPanel(host: host)
        let urls = files(host, ["one.txt", "two.txt", "three.txt"])
        panel.dropped(urls)
        panel.dropped([urls[1]])
        #expect(panel.debugState()["count"] as? Int == 3)
        let p = Draw.panel(panel, "shelf/three")
        #expect(Draw.click(panel, p, "shelf.remove:\(urls[0].path)"))
        #expect(panel.debugState()["names"] as? [String] == ["two.txt", "three.txt"])
        #expect(FileManager.default.fileExists(atPath: urls[0].path), "taking it off the shelf leaves the file alone")
        #expect(Draw.click(panel, p, "shelf.item:\(urls[2].path)"))
        #expect(host.revealed.map(\.lastPathComponent) == ["three.txt"])
        panel.act(Action("shelf.clear"))
        #expect(panel.debugState()["count"] as? Int == 0)
        #expect(urls.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
    }

    @Test func draggingOutCopiesOrMoves() {
        let host = FakeHost()
        let panel = ShelfPanel(host: host)
        let urls = files(host, ["one.txt", "two.txt"])
        panel.dropped(urls)
        let item = Action("shelf.item", urls[0].path)
        #expect((panel.dragItems(item).first as? NSURL)?.lastPathComponent == "one.txt")
        #expect(panel.dragOperations(item) == .copy)
        panel.dragEnded(item, operation: .copy)
        #expect(panel.debugState()["count"] as? Int == 2, "a copied file stays for the next place")

        let p = Draw.panel(panel, "shelf/copy")
        #expect(Draw.click(panel, p, "shelf.mode:move"))
        Draw.panel(panel, "shelf/move")
        #expect(panel.dragOperations(item) == .move)
        panel.dragEnded(item, operation: [])
        #expect(panel.debugState()["count"] as? Int == 2, "let go over nothing: it stays")
        panel.dragEnded(item, operation: .move)
        #expect(panel.debugState()["names"] as? [String] == ["two.txt"])
        let kept: Shelf = host.kept("shelf.json", Shelf())
        #expect(kept.move && kept.paths.count == 1)
    }

    @Test func aFileThatIsGoneLeavesTheShelf() {
        let host = FakeHost()
        let urls = files(host, ["here.txt"])
        let paths = [urls[0].path, "/nowhere/gone.txt", "/Volumes/Condu test stick/away.txt"]
        host.keep("shelf.json", Shelf(paths: paths, move: true))
        host.fakeSources().gone = Set(paths.dropFirst()).union(["/Volumes/Condu test stick"])
        let panel = ShelfPanel(host: host)
        panel.opened()
        #expect(panel.debugState()["names"] as? [String] == ["here.txt", "away.txt"], "one on a disk that was pulled out stays")
        #expect(panel.debugState()["move"] as? Bool == true)
    }

    /// A server out of reach holds the answer up for long: the island must not wait for it.
    /// The files are looked for in the background, so one that is gone can leave the list under a press.
    @Test func aPressEndsOnTheFileItBeganOnWhenAnotherLeavesTheShelfMeanwhile() throws {
        let host = FakeHost()
        let held = HeldWork(host), mac = host.fakeSources()
        mac.gone = ["/files/gone.txt"]
        host.keep("shelf.json", Shelf(paths: ["/files/gone.txt", "/files/a.txt", "/files/b.txt"]))
        let panel = ShelfPanel(host: host)
        func names() -> [String]? { panel.debugState()["names"] as? [String] }
        func second(_ id: String) throws -> HitRegion {
            let all = Draw.panel(panel, "shelf/pressed")?.hits.regions.filter { $0.action.id == id } ?? []
            return try #require(all.count > 1 ? all[1] : nil)
        }
        panel.opened()
        let (file, off) = (try second("shelf.item"), try second("shelf.remove"))
        held.release()
        #expect(names() == ["a.txt", "b.txt"])
        #expect((panel.dragItems(file.action).first as? NSURL)?.lastPathComponent == "a.txt")
        panel.press(Press(action: file.action, phase: .up, x: file.rect.midX, y: file.rect.midY, rect: file.rect))
        #expect(host.revealed.map(\.lastPathComponent) == ["a.txt"])
        panel.press(Press(action: off.action, phase: .up, x: off.rect.midX, y: off.rect.midY, rect: off.rect))
        #expect(names() == ["b.txt"])
    }

    @Test func theFilesAreLookedForWithoutHoldingTheIslandUp() {
        let host = FakeHost()
        let held = HeldWork(host), mac = host.fakeSources()
        var looks: [String] = []
        mac.looked = { looks.append($0) }
        mac.icons = { _ in NSImage(size: NSSize(width: 8, height: 8)) }
        let there = "/files/here.txt", gone = "/files/gone.txt", away = "/Volumes/Condu test server/away.txt"
        mac.gone = [gone, away, "/Volumes/Condu test server"]
        host.keep("shelf.json", Shelf(paths: [there, gone, away], move: true))
        let panel = ShelfPanel(host: host)
        func names() -> [String]? { panel.debugState()["names"] as? [String] }
        panel.opened()
        Draw.panel(panel, "shelf/not-looked-at-yet")
        #expect(looks.isEmpty && names() == ["here.txt", "gone.txt", "away.txt"], "neither to open the tab nor to draw it")
        held.release()
        #expect(names() == ["here.txt", "away.txt"])
        looks = []
        Draw.panel(panel, "shelf/one-away")
        #expect(Set(looks) == [there], "the one that is away could hold the island up again")
        // One that hangs is asked for once, however often the tab is opened meanwhile, and once more after.
        looks = []
        for _ in 0..<5 {
            panel.closed()
            panel.opened()
        }
        held.release()
        #expect(looks.filter { $0 == there }.count == 1)
        held.release()
        #expect(looks.filter { $0 == there }.count == 2)
        held.release()
        // A file that was away from its place is put back and dropped again before the answer is in.
        mac.gone.insert(there)
        panel.opened()
        var answer: (() -> Void)?
        host.services.work.main = { answer = $0 }
        held.release()
        mac.gone.remove(there)
        panel.dropped([URL(fileURLWithPath: there)])
        host.services.work.main = { $0() }
        answer?()
        held.release()
        #expect(names() == ["here.txt", "away.txt"], "an old answer takes nothing away")
        // One that leaves the list while another is dragged out: the dragged one is the one that has moved.
        panel.dropped([URL(fileURLWithPath: "/files/new.txt")])
        #expect(names() == ["new.txt", "here.txt", "away.txt"])
        mac.gone.insert("/files/new.txt")
        panel.opened()
        let item = Action("shelf.item", there)
        _ = panel.dragItems(item)
        held.release()
        panel.dragEnded(item, operation: .move)
        #expect(names() == ["away.txt"])
    }
}

@Suite struct ClipboardTab {
    static func png(_ w: Int, _ h: Int, _ colour: NSColor) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                   isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        colour.setFill()
        NSRect(x: 0, y: 0, width: w, height: h).fill()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: w / 4, y: h / 4, width: w / 2, height: h / 2)).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    func made(_ host: FakeHost) -> (ClipboardPanel, FakeBoard) {
        let board = host.fakeBoard()
        let panel = ClipboardPanel(host: host)
        panel.start()
        return (panel, board)
    }

    func copyAll(_ panel: ClipboardPanel, _ board: FakeBoard) {
        TestClock.set()
        let things: [PasteboardContent] = [
            PasteboardContent(text: "Dear Ms Okafor,\n\nthank you for the offer.\n   We would like to accept."),
            PasteboardContent(text: "https://example.org/articles/2026/a-very-long-address-that-does-not-fit-in-one-line-of-the-list?ref=newsletter"),
            PasteboardContent(png: Painter.png(Draw.photo("pika").flatMap { NSBitmapImageRep(data: $0)?.cgImage } ?? landscape(1440, 900, hue: 200, seed: 3))!),
            PasteboardContent(files: ["Invoice 0042.pdf", "Invoice 0043.pdf", "terms.txt"].map { "\(FakeSources.home)/Documents/\($0)" }),
            PasteboardContent(text: "42 Rue de la Paix"),
            PasteboardContent(files: ["\(FakeSources.home)/Desktop/sketch.png"]),
        ]
        for t in things {
            board.copy(t)
            panel.look()
            TestClock.advance(minutes: 7)
        }
    }

    /// Some apps empty the clipboard first and hand over what was copied a moment later, without another change.
    @Test func aCopyThatIsNotThereYetIsLookedForAgain() {
        let host = FakeHost()
        let (panel, board) = made(host)
        board.content = nil
        board.changeCount += 1
        panel.look()
        board.content = PasteboardContent(png: Self.png(64, 64, .systemTeal))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 1)
        // One that stays empty is let go after a few looks: nothing is asked at every look for ever.
        board.content = nil
        board.changeCount += 1
        for _ in 0...ClipboardPanel.looksAgain { panel.look() }
        board.askedForPictures = nil
        board.content = PasteboardContent(text: "too late")
        panel.look()
        #expect(board.askedForPictures == nil && panel.debugState()["count"] as? Int == 1)
    }

    /// Condu ended (a power cut) after a copied picture was written and before the list was.
    @Test func aPictureNoListKnowsIsTakenAwayAtTheNextStart() throws {
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, board) = made(host)
        copyAll(panel, board)
        panel.stop()
        let folder = host.gate.dataDir.appendingPathComponent("clipboard")
        func names() -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted() }
        let known = names()
        #expect(known.count == 1)
        try host.gate.write(Self.png(9, 9, .red), to: folder.appendingPathComponent("lost.png"))
        made(host).0.stop()
        #expect(names() == known, "the one of the list stays")
        // The list itself couldn't be read and lies aside: the pictures may be its.
        try host.gate.write("{", to: host.gate.dataDir.appendingPathComponent("clipboard.json"))
        for _ in 0..<2 { made(host).0.stop() }
        #expect(names() == known)
    }

    /// Settings can switch the history off at any time: from then on nothing is looked at.
    @Test func switchedOffWhileItRunsNothingMoreIsTaken() {
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, board) = made(host)
        board.copy(PasteboardContent(text: "before"))
        panel.look()
        host.onConfig = { panel.configChanged() }
        host.setConfig(table: "clipboard", key: "enabled", value: "false")
        board.copy(PasteboardContent(text: "meanwhile"))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 1 && panel.debugState()["watching"] as? Bool == false)
        host.setConfig(table: "clipboard", key: "enabled", value: "true")
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 1, "nor afterwards what was copied meanwhile")
        panel.stop()
    }

    @Test func drawsOffEmptyAndFull() {
        defer { TestClock.reset() }
        let off = FakeHost(config: "[clipboard]\nenabled = false\n")
        let (quiet, quietBoard) = made(off)
        quietBoard.copy(PasteboardContent(text: "not kept"))
        quiet.look()
        let p0 = Draw.panel(quiet, "clipboard/off")
        #expect(quiet.debugState()["watching"] as? Bool == false)
        #expect(Draw.click(quiet, p0, "clip.enable"))
        #expect(off.sets == ["clipboard.enabled=true"])
        quiet.stop()

        let host = FakeHost()
        let (panel, board) = made(host)
        panel.opened()
        Draw.panel(panel, "clipboard/empty")
        copyAll(panel, board)
        let p = Draw.panel(panel, "clipboard/all")
        Draw.panel(panel, "clipboard/all-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "clipboard/all-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        #expect(panel.debugState()["count"] as? Int == 6)
        #expect(panel.debugState()["kinds"] as? [String: Int] == ["text": 2, "link": 1, "image": 1, "files": 2])
        #expect(p?.fields.map(\.id) == ["clip.q"])

        panel.act(Action("clip.tab", "pictures"))
        Draw.panel(panel, "clipboard/pictures")
        #expect(panel.debugState()["shown"] as? Int == 1)
        panel.act(Action("clip.tab", "all"))
        panel.fieldChanged("clip.q", "invoice")
        Draw.panel(panel, "clipboard/found")
        #expect(panel.debugState()["shown"] as? Int == 1)
        panel.fieldChanged("clip.q", "zebra")
        Draw.panel(panel, "clipboard/nothing-found")
        panel.stop()
    }

    @Test func aCardReadsNoMoreOfALongTextThanItCanShow() {
        let host = FakeHost()
        let (panel, board) = made(host)
        board.copy(PasteboardContent(text: "\n  first\n\n second" + String(repeating: "\n", count: 50_000) + "far below"))
        panel.look()
        board.copy(PasteboardContent(text: String(repeating: "{\"minified\":true},", count: 5000)))
        panel.look()
        let drawn = TextWork.count { Draw.panel(panel, "clipboard/long") }.drawn
        #expect(drawn.contains("first\nsecond"), "the lines after the first letters are not looked for")
        panel.stop()
    }

    @Test func theHistoryIsSearchedOnceForWhatIsTypedNotAtEveryDraw() {
        let host = FakeHost()
        let (panel, board) = made(host)
        func copy(_ text: String) {
            board.copy(PasteboardContent(text: text))
            panel.look()
        }
        ["apple pie", "https://example.org/apple", "pear"].forEach(copy)
        panel.opened()
        /// The rows, after three draws, and how many texts were folded for all three.
        func rows() -> (ids: [String], folded: Int) {
            var p: Painter?
            let work = TextWork.count { for _ in 0..<3 { p = Draw.panel(panel, "clipboard/searched") } }
            return (p?.hits.regions.filter { $0.action.id == "clip.copy" }.map(\.action.arg) ?? [], work.folded)
        }
        // Each search folds what was typed and every text looked at, once.
        func expect(_ ids: [String], folded: Int, _ what: String, sourceLocation: SourceLocation = #_sourceLocation) {
            let got = rows()
            #expect(got.ids == ids && got.folded == folded, "\(what): \(got)", sourceLocation: sourceLocation)
        }
        expect(["3", "2", "1"], folded: 1, "nothing typed")
        panel.fieldChanged("clip.q", "apple")
        expect(["2", "1"], folded: 4, "typed")
        expect(["2", "1"], folded: 0, "nothing changed")
        panel.fieldChanged("clip.q", "pear")
        expect(["3"], folded: 4, "something else typed")
        panel.fieldChanged("clip.q", "apple")
        copy("apple juice")
        expect(["4", "2", "1"], folded: 5, "something new copied")
        copy("apple pie")
        expect(["1", "4", "2"], folded: 5, "copied again")
        panel.act(Action("clip.tab", "text"))
        expect(["1", "4"], folded: 4, "another chip")
        panel.act(Action("clip.tab", "pinned"))
        expect([], folded: 1, "none is pinned")
        panel.act(Action("clip.pin", "1"))
        expect(["1"], folded: 2, "pinned")
        panel.act(Action("clip.tab", "all"))
        panel.act(Action("clip.delete", "4"))
        expect(["1", "2"], folded: 4, "deleted")
        for _ in 0..<2 { panel.act(Action("clip.clear")) }
        expect(["1"], folded: 2, "cleared")
        panel.closed()
        panel.opened()
        expect(["1"], folded: 1, "opened again: nothing typed")
        panel.stop()
    }

    @Test func whatIsThereAtTheStartIsNotTakenAndTheSameIsNotTakenTwice() {
        let host = FakeHost()
        let board = host.fakeBoard()
        board.copy(PasteboardContent(text: "copied before Condu ran"))
        let panel = ClipboardPanel(host: host)
        panel.start()
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 0)
        board.copy(PasteboardContent(text: "one"))
        panel.look()
        panel.look()
        board.copy(PasteboardContent(text: "two"))
        panel.look()
        board.copy(PasteboardContent(text: "one"))
        panel.look()
        board.copy(PasteboardContent(text: "   \n"))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 2)
        panel.stop()
        let kept: ClipStore = host.kept("clipboard.json", ClipStore())
        #expect(kept.items.map(\.text) == ["one", "two"], "stopping writes what waited")
    }

    @Test func aPasswordManagersCopyIsNotKept() {
        let host = FakeHost()
        let (panel, board) = made(host)
        board.copy(PasteboardContent(text: "hunter2-made-up", concealed: true))
        panel.look()
        board.copy(PasteboardContent(text: "a one-time thing", transient: true))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 0)
        panel.stop()
    }

    @Test func whenAskedToItIsKeptSealed() throws {
        let host = FakeHost(config: "[clipboard]\nkeep_private = true\n")
        let (panel, board) = made(host)
        board.copy(PasteboardContent(text: "hunter2-made-up", concealed: true))
        panel.look()
        panel.opened()
        let p = Draw.panel(panel, "clipboard/private")
        #expect(panel.debugState()["secret"] as? Int == 1)
        panel.stop()
        let onDisk = try String(contentsOf: host.gate.dataDir.appendingPathComponent("clipboard.json"), encoding: .utf8)
        #expect(!onDisk.contains("hunter2"), "the text itself never reaches the disk")
        let mode = try FileManager.default.attributesOfItem(atPath: host.gate.dataDir.appendingPathComponent("seal.key").path)[.posixPermissions]
        #expect((mode as? NSNumber)?.intValue == 0o600)

        // Copying it back gives the text, marked private again, and no second entry.
        panel.fieldChanged("clip.q", "hunter")
        #expect(panel.debugState()["shown"] as? Int == 0, "private text is not searched")
        panel.fieldChanged("clip.q", "")
        let id = p?.hits.regions.first { $0.action.id == "clip.copy" }?.action.arg ?? ""
        panel.act(Action("clip.copy", id))
        #expect(board.content == PasteboardContent(text: "hunter2-made-up", concealed: true))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 1)
    }

    @Test func onlyTextOfAPrivateCopyIsKeptEvenWhenAsked() {
        let host = FakeHost(config: "[clipboard]\nkeep_private = true\n")
        let (panel, board) = made(host)
        board.copy(PasteboardContent(png: Self.png(40, 30, .red), concealed: true))
        panel.look()
        board.copy(PasteboardContent(files: ["\(FakeSources.home)/Documents/secret.pdf"], concealed: true))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 0, "a private picture or list of files is kept unsealed otherwise")
        #expect(pictureFiles(host).isEmpty)
        panel.stop()
    }

    @Test func copyingBackPinningAndDeleting() throws {
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, board) = made(host)
        panel.opened()
        copyAll(panel, board)
        let folder = host.gate.dataDir.appendingPathComponent("clipboard")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 1)

        var p = Draw.panel(panel, "clipboard/before")
        let ids = p?.hits.regions.filter { $0.action.id == "clip.copy" }.map(\.action.arg) ?? []
        #expect(ids.count >= 4)
        // The oldest shown (the letter) is copied back: it is on the clipboard and first in the list.
        let kept: ClipStore = { panel.stop(); return host.kept("clipboard.json", ClipStore()) }()
        let letter = try #require(kept.items.last)
        panel.start()
        panel.act(Action("clip.copy", String(letter.id)))
        #expect(board.content?.text?.hasPrefix("Dear Ms Okafor") == true)
        #expect(host.popups.last?.title == "Copied")
        #expect(host.collapses == 1)
        #expect(panel.debugState()["count"] as? Int == 6)

        panel.act(Action("clip.pin", String(letter.id)))
        p = Draw.panel(panel, "clipboard/pinned")
        #expect(panel.debugState()["pinned"] as? Int == 1)
        let picture = try #require(kept.items.first { $0.kind == .image })
        #expect((panel.dragItems(Action("clip.copy", String(picture.id))).first as? NSURL)?.pathExtension == "png")
        panel.act(Action("clip.delete", String(picture.id)))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty, "a deleted picture's file goes too")
        #expect(Draw.click(panel, p, "clip.clear"))
        #expect(panel.debugState()["count"] as? Int == 5, "asked first")
        p = Draw.panel(panel, "clipboard/clear-asked")
        Draw.panel(panel, "clipboard/clear-asked-narrow", w: Draw.narrow.w)
        #expect(p?.fields.isEmpty == true && TextWork.count { Draw.panel(panel, "clipboard/clear-asked") }.drawn.contains("Pinned ones stay"))
        #expect(Draw.click(panel, p, "clip.clear"))
        #expect(panel.debugState()["count"] as? Int == 1, "what is pinned stays")
        Draw.panel(panel, "clipboard/only-pinned")
        panel.stop()
    }

    func pictureFiles(_ host: FakeHost) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: host.gate.dataDir.appendingPathComponent("clipboard").path)) ?? [])
    }

    @Test func aPictureIsMadeInTheBackground() {
        let host = FakeHost()
        let (panel, board) = made(host)
        let held = HeldWork(host)
        board.copy(PasteboardContent(png: Self.png(40, 30, .red)))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 0, "nothing of the picture is done on the calling thread")
        held.release()
        #expect(panel.debugState()["count"] as? Int == 1)
        #expect(pictureFiles(host).count == 1)
        panel.stop()
        let kept: ClipStore = host.kept("clipboard.json", ClipStore())
        #expect(kept.items.first.map { [$0.width, $0.height] } == [40, 30])
    }

    @Test func aNewerCopyWaitsForTheOlderPicture() {
        let host = FakeHost()
        let (panel, board) = made(host)
        let held = HeldWork(host)
        board.copy(PasteboardContent(png: Self.png(40, 30, .red)))
        panel.look()
        board.copy(PasteboardContent(text: "after the picture"))
        panel.look()
        held.release()
        panel.look()
        panel.stop()
        let kept: ClipStore = host.kept("clipboard.json", ClipStore())
        #expect(kept.items.map(\.kind) == [.text, .image], "the list is in the order of copying")
    }

    @Test func smallPicturesAreMadeInTheBackgroundOncePerFile() {
        let host = FakeHost()
        let (panel, board) = made(host)
        board.copy(PasteboardContent(png: Self.png(400, 300, .red)))
        panel.look()
        panel.opened()
        let held = HeldWork(host)
        var asked = 0
        let run = host.services.work.run
        host.services.work.run = { asked += 1; run($0) }
        Draw.panel(panel, "clipboard/picture-waiting")
        Draw.panel(panel, "clipboard/picture-waiting")
        #expect(panel.debugState()["thumbs"] as? Int == 0, "nothing is read while drawing")
        #expect(asked == 1, "asked once per file, not at every draw")
        held.release()
        #expect(panel.debugState()["thumbs"] as? Int == 1)
        Draw.panel(panel, "clipboard/picture-there")
        #expect(asked == 1)

        // An answer that comes after the tab was closed is let go.
        for _ in 0..<2 { panel.act(Action("clip.clear")) }
        board.copy(PasteboardContent(png: Self.png(30, 20, .blue)))
        panel.look()
        held.release()
        Draw.panel(panel, "clipboard/picture-waiting")
        panel.closed()
        held.release()
        #expect(panel.debugState()["thumbs"] as? Int == 0)
        panel.stop()
    }

    @Test func aTIFFPictureIsKeptAsPNG() throws {
        let host = FakeHost()
        let (panel, board) = made(host)
        let tiff = try #require(NSBitmapImageRep(data: Self.png(40, 30, .red))?.tiffRepresentation)
        board.copy(PasteboardContent(tiff: tiff))
        panel.look()
        let name = try #require(pictureFiles(host).first)
        #expect(name.hasSuffix(".png"))
        let file = host.gate.dataDir.appendingPathComponent("clipboard").appendingPathComponent(name)
        #expect(try Data(contentsOf: file).prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        #expect(panel.debugState()["count"] as? Int == 1)
        // It is the picture that was copied...
        let kept = try #require(NSBitmapImageRep(data: try Data(contentsOf: file)))
        #expect(kept.pixelsWide == 40 && kept.pixelsHigh == 30 && (kept.colorAt(x: 20, y: 15)?.redComponent ?? 0) > 0.9)
        // ...and of the file its bytes went through on the way, nothing is left behind.
        let left = (try? FileManager.default.contentsOfDirectory(atPath: host.gate.tempDir.path)) ?? []
        #expect(!left.contains { $0.hasPrefix("work-") }, "\(left)")
    }

    /// Against the real macOS, on a clipboard of the test's own.
    @Test func aPictureIsPutThereAsPNGAloneAndOtherAppsGetATIFFFromMacOS() throws {
        let name = "dev.condu.test.\(UUID().uuidString)"
        setenv("CONDU_PASTEBOARD", name, 1)
        defer { unsetenv("CONDU_PASTEBOARD") }
        let ours = MacPasteboard(), other = NSPasteboard(name: NSPasteboard.Name(name)), png = Self.png(40, 30, .red)
        defer { other.releaseGlobally() }
        ours.write(PasteboardContent(png: png))
        #expect(other.pasteboardItems?.map(\.types) == [[.png]], "unpacked, a large screenshot is 59 MB")
        #expect(ours.read(pictures: true) == PasteboardContent(png: png))
        #expect(other.availableType(from: [.tiff]) == .tiff && other.canReadObject(forClasses: [NSImage.self], options: nil))
        #expect(other.data(forType: .tiff).flatMap(NSBitmapImageRep.init(data:))?.pixelsWide == 40)
        #expect(NSImage(pasteboard: other)?.representations.first?.pixelsHigh == 30)
    }

    @Test func withPicturesOffTheirBytesAreNotEvenRead() {
        let host = FakeHost(config: "[clipboard]\nmax_images_mb = 0\n")
        let (panel, board) = made(host)
        board.copy(PasteboardContent(text: "text"))
        panel.look()
        #expect(board.askedForPictures == false)
        panel.stop()
    }

    @Test func aPictureIsNotKeptWhenPicturesWereSwitchedOffMeanwhile() {
        let host = FakeHost()
        let (panel, board) = made(host)
        let held = HeldWork(host)
        board.copy(PasteboardContent(png: Self.png(40, 30, .red)))
        panel.look()
        host.setConfig(table: "clipboard", key: "max_images_mb", value: "0")
        panel.configChanged()
        held.release()
        #expect(panel.debugState()["count"] as? Int == 0)
        #expect(pictureFiles(host).isEmpty, "the file made for it goes again")
        panel.stop()
    }

    @Test func aPictureLeavesNoFileWhenItsTabWasSwitchedOffMeanwhile() {
        let host = FakeHost()
        // As with the real queues: the work is over and forgotten before its answer reaches the main thread.
        var slow: [() -> Void] = [], answers: [() -> Void] = []
        let work = Work.inline
        work.run = { slow.append($0) }
        work.main = { answers.append($0) }
        host.services.slots["work"] = work
        do {
            // As the island does it: stopped and let go.
            let (panel, board) = made(host)
            board.copy(PasteboardContent(png: Self.png(40, 30, .red)))
            panel.look()
            panel.stop()
        }
        while !slow.isEmpty { slow.removeFirst()() }
        #expect(pictureFiles(host).count == 1)
        answers.forEach { $0() }
        #expect(pictureFiles(host).isEmpty)
    }

    @Test func aPictureIsMadeLargeEnoughToFillItsCard() {
        #expect(ClipboardPanel.thumbSide(1600, 1000) == 384 && ClipboardPanel.thumbSide(64, 64) == 264 && ClipboardPanel.thumbSide(1000, 1600) == 423)
        #expect(ClipboardPanel.thumbSide(1600, 100) == 1024 && ClipboardPanel.thumbSide(0, 0) == 264)
    }

    @Test func onlyTheSmallPicturesNearTheViewAreHeld() {
        let host = FakeHost()
        let (panel, board) = made(host)
        for i in 0..<(ClipboardPanel.mostThumbs + 12) {
            board.copy(PasteboardContent(png: Self.png(20 + i, 20, .red)))
            panel.look()
        }
        panel.opened()
        for _ in 0..<40 {
            Draw.panel(panel, "clipboard/many-pictures")
            panel.scrolled(dy: -150, x: 10, y: 60)
        }
        let p = Draw.panel(panel, "clipboard/many-pictures-end")
        #expect(p?.hits.region(for: Action("clip.copy", "1")) != nil, "the wheel goes through the cards to the oldest")
        #expect((panel.debugState()["thumbs"] as? Int ?? 99) <= ClipboardPanel.mostThumbs + 6)
        panel.stop()
    }

    @Test func whatPinsACardOrTakesItAwayShowsUnderThePointer() {
        let host = FakeHost()
        let (panel, board) = made(host)
        for text in ["one", "two"] {
            board.copy(PasteboardContent(text: text))
            panel.look()
        }
        panel.opened()
        func picture(_ on: String?) -> Data? {
            Painter.picture(width: Draw.usual.w, height: Draw.usual.h, theme: host.theme) { p in
                p.hovered = on.map(Action.init(parsing:))
                panel.draw(p, Rect(x: 0, y: 0, w: Draw.usual.w, h: Draw.usual.h))
            }.image?.dataProvider?.data as Data?
        }
        let off = picture(nil), on = picture("clip.copy:1"), over = picture("clip.delete:1")
        #expect(off != on && on != over)
        panel.act(Action("clip.pin", "1"))
        #expect(picture(nil) != off, "a pinned one always says so")
        panel.stop()
    }

    @Test func aPictureIsNotKeptWhenTheHistoryWasStoppedMeanwhile() {
        let host = FakeHost()
        let (panel, board) = made(host)
        let held = HeldWork(host)
        board.copy(PasteboardContent(png: Self.png(40, 30, .red)))
        panel.look()
        panel.stop()
        held.release()
        #expect(panel.debugState()["count"] as? Int == 0)
        #expect(pictureFiles(host).isEmpty)
    }

    @Test func thereIsAMostAndPicturesCanBeSwitchedOff() {
        let host = FakeHost(config: "[clipboard]\nmax_items = 20\nmax_images_mb = 0\n")
        let (panel, board) = made(host)
        for i in 0..<30 {
            board.copy(PasteboardContent(text: "line \(i)"))
            panel.look()
        }
        board.copy(PasteboardContent(png: Self.png(10, 10, .red)))
        panel.look()
        #expect(panel.debugState()["count"] as? Int == 20)
        #expect((panel.debugState()["kinds"] as? [String: Int])?["image"] == nil)
        panel.stop()
    }
}

@Suite struct WidgetsTab {
    func made(_ host: FakeHost) -> (WidgetsPanel, FakeVolumes, [String]) {
        let volumes = host.fakeVolumes()
        let chime = Chime()
        host.services.slots["chime"] = chime
        let panel = WidgetsPanel(host: host)
        panel.start()
        panel.opened()
        return (panel, volumes, [])
    }

    @Test func drawsDrivesAndTheTimerInEveryState() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        var sounds: [String] = []
        let (panel, _, _) = made(host)
        host.services.chime.play = { sounds.append($0) }
        var p = Draw.panel(panel, "widgets/idle")
        Draw.panel(panel, "widgets/idle-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "widgets/idle-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        #expect(Draw.click(panel, p, "timer.set:25"))
        #expect(Draw.click(panel, p, "timer.more"))
        #expect(panel.debugState()["totalMs"] as? Int == 26 * 60_000)
        #expect(Draw.click(panel, p, "timer.start"))
        #expect(panel.isLive)
        #expect(host.liveChanges == 1)
        TestClock.advance(minutes: 10.5)
        p = Draw.panel(panel, "widgets/running")
        Draw.panel(panel, "widgets/running-narrow", w: Draw.narrow.w)
        // In an island made wider (`expanded_w`) the timer's buttons have room for their words.
        Draw.panel(panel, "widgets/running-wide", w: 700)
        func everyWidth(_ name: String) {
            for w in stride(from: 480.0, through: 700, by: 20) {
                Languages.fits("widgets/\(name)-\(Int(w))", w: w, h: Draw.usual.h, theme: host.theme) { panel.draw($0, $1) }
            }
        }
        everyWidth("running")
        #expect(abs((panel.debugState()["leftMs"] as? Int ?? 0) - (15 * 60_000 + 30_000)) < 2000)

        // The closed island shows what is left, on a notch and without one.
        let notch = ScreenInfo(id: "1", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 33)
        let plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        for (name, screen) in [("notch", notch), ("plain", plain)] {
            let layout = Placement.layout(screen, IslandConfig(), .collapsed)
            var drew = false
            Draw.closed("widgets/closed-\(name)", layout, on: screen, theme: host.theme, fill: RGBA(0, 0, 0)) { painter in
                drew = panel.drawClosed(painter, layout)
            }
            #expect(drew)
        }

        #expect(Draw.click(panel, p, "timer.pause"))
        TestClock.advance(minutes: 30)
        p = Draw.panel(panel, "widgets/paused")
        Draw.panel(panel, "widgets/paused-wide", w: 700)
        everyWidth("paused")
        #expect(!panel.isLive)
        #expect(abs((panel.debugState()["leftMs"] as? Int ?? 0) - (15 * 60_000 + 30_000)) < 2000)
        #expect(Draw.click(panel, p, "timer.start"))
        TestClock.advance(minutes: 15.6)
        NotificationCenter.default.post(name: ControlServer.clockMoved, object: nil)
        Draw.panel(panel, "widgets/ended")
        #expect(panel.debugState()["timer"] as? String == "ended")
        #expect(host.popups.map(\.title) == ["Time is up"])
        #expect(host.popups.first?.canWait == true)
        if let popup = host.popups.first {
            let layout = Placement.layout(notch, IslandConfig(), popup.size)
            Draw.closed("widgets/popup-over", layout, on: notch, theme: host.theme) { painter in
                PopupDrawing.draw(painter, popup, layout, notch: true)
                #expect(painter.edge?.value == 1 && painter.edge?.color == Painter.orange)
            }
        }
        #expect(sounds == ["Glass"])
        #expect(!panel.isLive)
        // What is over says so on the edge as well, until it is answered: five more minutes, or done.
        p = Draw.panel(panel, "widgets/ended-narrow", w: Draw.narrow.w)
        #expect(p?.edge?.value == 1 && p?.edge?.color == Painter.orange)
        #expect(Draw.click(panel, p, "timer.again"))
        #expect(panel.isLive && abs((panel.debugState()["leftMs"] as? Int ?? 0) - 5 * 60_000) < 2000)
        panel.act(Action("timer.reset"))
        #expect(Draw.panel(panel, "widgets/answered")?.edge == nil)
        panel.stop()
    }

    /// Above an hour the time has seven letters: the room beside a notch and the narrowest closed island are made for five.
    @Test func aCountdownOfAnyLengthIsWholeOnTheClosedIsland() {
        TestClock.set()
        defer { TestClock.reset() }
        let notch = ScreenInfo(id: "1", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 33)
        let plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        var narrow = IslandConfig()
        narrow.collapsedW = 110
        for minutes in [59, 75, 24 * 60] {
            let host = FakeHost()
            let (panel, _, _) = made(host)
            panel.act(Action("timer.set", "\(minutes)"))
            panel.act(Action("timer.start"))
            for (name, screen, cfg) in [("notch", notch, IslandConfig()), ("plain", plain, IslandConfig()), ("narrow", plain, narrow)] {
                let layout = Placement.layout(screen, cfg, .collapsed)
                let texts = TextWork.look(instead: { $0 }) {
                    Draw.closed("widgets/closed-\(name)-\(minutes)", layout, on: screen, theme: host.theme, fill: RGBA(0, 0, 0)) { p in
                        #expect(panel.drawClosed(p, layout))
                    }
                }
                let left = texts.filter { $0.text.string.contains(":") }
                #expect(!left.isEmpty && !left.contains { Languages.isCut($0.text, in: $0.room.size) }, "\(minutes) minutes, \(name)")
            }
            panel.stop()
        }
    }

    @Test func aRunningTimerSurvivesARestart() {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        let (panel, _, _) = made(host)
        panel.act(Action("timer.set", "45"))
        panel.act(Action("timer.start"))
        panel.stop()
        TestClock.advance(minutes: 5)
        let (again, _, _) = made(host)
        #expect(again.debugState()["timer"] as? String == "running")
        #expect(abs((again.debugState()["leftMs"] as? Int ?? 0) - 40 * 60_000) < 2000)
        again.stop()
        // One that ran out while Condu was not running says so at the next start.
        TestClock.advance(minutes: 60)
        let (late, _, _) = made(host)
        #expect(late.debugState()["timer"] as? String == "ended")
        #expect(host.popups.count == 1)
        late.stop()
    }

    @Test func drivesAreOpenedAndEjected() {
        let host = FakeHost()
        let (panel, volumes, _) = made(host)
        let p = Draw.panel(panel, "widgets/drives")
        #expect(p?.hits.region(for: Action("drive.eject", "0")) == nil, "the Mac's own disk can't be ejected")
        #expect(Draw.click(panel, p, "drive.open:2"))
        #expect(host.opened.map(\.path) == ["/Volumes/CAMERA"])
        #expect(Draw.click(panel, p, "drive.eject:1"))
        #expect(volumes.ejected == ["/Volumes/Backup"])
        #expect(panel.debugState()["drives"] as? Int == 2)
        volumes.ejectWorks = false
        panel.act(Action("drive.eject", "1"))
        #expect(host.popups.last?.title == "CAMERA is in use")
        Draw.panel(panel, "widgets/two-drives")
        volumes.list = []
        panel.closed()
        panel.opened()
        Draw.panel(panel, "widgets/no-drives")
        panel.stop()
    }

    /// A network drive out of reach holds the answer up for long: the island must not wait for it.
    @Test func theDrivesAreReadWithoutHoldingTheIslandUp() throws {
        let host = FakeHost()
        let held = HeldWork(host)
        let (panel, volumes, _) = made(host)
        func drives() -> Int? { panel.debugState()["drives"] as? Int }
        func picture() -> Data? {
            let room = Rect(x: 0, y: 0, w: 608, h: 204)
            let drawn = Painter.picture(width: room.w, height: room.h, theme: host.theme) { panel.draw($0, room) }
            return drawn.image?.dataProvider?.data as Data?
        }
        #expect(volumes.reads == 0 && drives() == 0)
        let before = picture()
        // A drive comes while the first answer is under way; then one answer is enough.
        volumes.changed?()
        held.release()
        #expect(drives() == 3)
        held.release()
        // One that hangs is asked once, however often the tab is opened meanwhile.
        let asked = volumes.reads
        for _ in 0..<5 {
            panel.closed()
            panel.opened()
        }
        held.release()
        #expect(volumes.reads == asked + 1)
        held.release()
        #expect(volumes.reads == asked + 2, "and once more, as the answer may be old")
        // Closed before the answer came: it is left alone.
        volumes.list.removeLast()
        panel.opened()
        panel.closed()
        let redraws = host.redraws
        held.release()
        #expect(drives() == 3 && host.redraws == redraws)
        panel.opened()
        held.release()
        #expect(drives() == 2)
        // Ejected, and read again in the background too.
        let reads = volumes.reads
        panel.act(Action("drive.eject", "1"))
        #expect(volumes.ejected.count == 1 && volumes.reads == reads)
        held.release()
        #expect(drives() == 1)
        // "No drives found" is said only once that is known.
        volumes.list = []
        volumes.changed?()
        held.release()
        #expect(drives() == 0 && picture() != before)
        panel.stop()
    }
}

/// The tabs in another language: longer words must still fit.
/// The row of picked apps in the Search tab.
@Suite struct TheRowOfAppsInSearch {
    static let names = ["Safari", "Notes", "Numbers", "Calculator", "Visual Studio Code", "Activity Monitor", "System Settings"]

    /// A made-up picture for an app: a coloured tile.
    static func tile(_ path: String) -> NSImage? {
        let colours: [NSColor] = [.systemBlue, .systemOrange, .systemGreen, .systemGray, .systemPurple, .systemTeal, .systemRed]
        let n = path.utf8.reduce(0) { $0 + Int($1) }
        return NSImage(size: NSSize(width: 64, height: 64), flipped: false) { r in
            colours[n % colours.count].setFill()
            NSBezierPath(roundedRect: r.insetBy(dx: 5, dy: 5), xRadius: 13, yRadius: 13).fill()
            NSColor.white.withAlphaComponent(0.85).setFill()
            NSBezierPath(ovalIn: r.insetBy(dx: 20, dy: 20)).fill()
            return true
        }
    }

    func made(_ host: FakeHost, running: [String] = []) -> (SearchPanel, FakeSources, ScriptedUsage) {
        let sources = host.fakeSources(), usage = host.fakeUsage()
        sources.icons = Self.tile
        usage.apps = running
        let panel = SearchPanel(host: host)
        panel.opened()
        return (panel, sources, usage)
    }

    func row(_ panel: SearchPanel) -> [String] { panel.debugState()["row"] as? [String] ?? [] }
    func app(_ name: String) -> SearchResult { SearchResult(kind: .app, name: name, target: "/Applications/\(name).app") }

    @Test func appsArePickedInTheTabAndWaitThereTheNextTime() {
        let host = FakeHost()
        let (panel, _, usage) = made(host)
        var p = Draw.panel(panel, "search/row-none")
        Draw.panel(panel, "search/row-none-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "search.pick"))
        #expect(panel.debugState()["picking"] as? Bool == true && host.focused == ["search.q"])
        p = Draw.panel(panel, "search/row-picking")
        #expect(Draw.click(panel, p, "search.open:/Applications/Safari.app"))
        #expect(Draw.click(panel, p, "search.open:/Applications/Calculator.app"))
        // Typing narrows the apps; Return picks like a click and opens nothing.
        panel.fieldChanged("search.q", "visual")
        #expect(panel.debugState()["results"] as? [String] == ["app:Visual Studio Code"])
        panel.fieldCommitted("search.q", "visual")
        p = Draw.panel(panel, "search/row-picking-narrow", w: Draw.narrow.w)
        #expect(row(panel) == ["Safari", "Calculator", "Visual Studio Code"])
        #expect(host.opened.isEmpty && host.collapses == 0)
        #expect(Draw.click(panel, p, "search.picked"))
        #expect(panel.debugState()["picking"] as? Bool == false && panel.debugState()["results"] as? [String] == [])
        panel.closed()

        // Another start of Condu: the row is there, and a dot says which run.
        usage.apps = ["Calculator"]
        let again = SearchPanel(host: host)
        again.opened()
        #expect(row(again) == ["Safari", "Calculator", "Visual Studio Code"])
        #expect(again.debugState()["running"] as? [String] == ["Calculator"])
        let kept: [SearchResult] = host.kept("apps.json", [])
        #expect(kept.map(\.target) == ["/Applications/Safari.app", "/Applications/Calculator.app", "/Applications/Visual Studio Code.app"])
    }

    @Test func aFullRowFitsWithLongNamesAndOpensWhatIsClicked() {
        let host = FakeHost()
        host.keep("apps.json", Self.names.map(app))
        host.keep("search.json", [app("Notes"), app("Console")])
        let (panel, _, _) = made(host, running: ["Safari", "Notes", "Visual Studio Code"])
        #expect(panel.debugState()["results"] as? [String] == ["app:Console"], "what is in the row isn't listed again")
        let p = Draw.panel(panel, "search/row")
        Draw.panel(panel, "search/row-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "search/row-light", theme: Theme.builtins().first { $0.name == "light" }!.theme)
        #expect(Draw.click(panel, p, "search.app:/Applications/Numbers.app"))
        #expect(host.opened.map(\.path) == ["/Applications/Numbers.app"] && host.collapses == 1)
        // Typing hides the row: the results need the room.
        panel.fieldChanged("search.q", "no")
        #expect(Draw.panel(panel, "search/scratch")?.hits.region(id: "search.app") == nil)
    }

    @Test func draggingMovesAnAppAndOpensNothing() throws {
        let host = FakeHost()
        host.keep("apps.json", ["Safari", "Notes", "Numbers"].map(app))
        let (panel, _, _) = made(host)
        let p = Draw.panel(panel, "search/scratch")
        let from = try #require(p?.hits.region(for: Action("search.app", "/Applications/Safari.app")))
        let last = try #require(p?.hits.region(for: Action("search.app", "/Applications/Numbers.app")))
        func send(_ phase: Press.Phase, _ x: Double) {
            panel.press(Press(action: from.action, phase: phase, x: x, y: from.rect.midY, rect: from.rect))
        }
        send(.down, from.rect.midX)
        send(.drag, from.rect.midX + 5)
        #expect(row(panel) == ["Safari", "Notes", "Numbers"], "a hand that isn't quite still moves nothing")
        send(.drag, last.rect.midX)
        send(.up, last.rect.midX)
        #expect(row(panel) == ["Notes", "Numbers", "Safari"] && host.opened.isEmpty)
        let kept: [SearchResult] = host.kept("apps.json", [])
        #expect(kept.map(\.name) == ["Notes", "Numbers", "Safari"])
        // The next press is a click again.
        send(.down, last.rect.midX)
        send(.up, last.rect.midX)
        #expect(host.opened.map(\.lastPathComponent) == ["Safari.app"])
    }

    @Test func anAppThatIsGoneIsNotShownButNotForgotten() {
        let host = FakeHost()
        host.keep("apps.json", ["Safari", "Notes"].map(app))
        let (panel, sources, _) = made(host)
        sources.gone = ["/Applications/Safari.app"]
        panel.closed()
        panel.opened()
        #expect(row(panel) == ["Notes"])
        sources.gone = []
        panel.closed()
        panel.opened()
        #expect(row(panel) == ["Safari", "Notes"])
    }

    @Test func theRowCanBeSwitchedOff() {
        let host = FakeHost(config: "[search]\napps = false\n")
        host.keep("apps.json", [app("Safari")])
        let (panel, _, _) = made(host)
        let p = Draw.panel(panel, "search/scratch")
        #expect(row(panel).isEmpty && p?.hits.region(id: "search.pick") == nil)
    }

    @Test func itFitsInTurkish() {
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: nil) }
        let host = FakeHost()
        let (panel, _, _) = made(host)
        let p = Draw.panel(panel, "search/row-none-tr-narrow", w: Draw.narrow.w)
        #expect(Draw.click(panel, p, "search.pick"))
        Draw.panel(panel, "search/row-picking-tr-narrow", w: Draw.narrow.w)
    }

    @Test func anAppIsOpenedAsAnAppAndEverythingElseAsWhatItIs() {
        #expect(IslandController.isApp(URL(fileURLWithPath: "/Applications/Visual Studio Code.app")))
        #expect(IslandController.isApp(URL(fileURLWithPath: "/Applications/Old.APP", isDirectory: true)))
        for other in ["https://example.org/page.app", "x-apple.systempreferences:com.apple.preference.sound"] {
            #expect(!IslandController.isApp(URL(string: other)!), "\(other)")
        }
        #expect(!IslandController.isApp(URL(fileURLWithPath: "/notes/app")) && !IslandController.isApp(URL(fileURLWithPath: "/notes/a.txt")))
    }

    /// The real Mac, read only, and only whether the Finder runs: no app's name is written anywhere.
    @Test func theRealMacSaysWhichOfSomeAppsRun() {
        let finder = "/System/Library/CoreServices/Finder.app"
        #expect(MacUsage().running(of: [finder, "/nowhere/at/all.app"]) == [finder])
        #expect(MacUsage().running(of: []).isEmpty)
    }
}

@Suite struct TabsInTurkish {
    @Test func everyBuiltTabFitsInTurkish() {
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer {
            I18n.shared.use(.en, folder: nil)
            TestClock.reset()
        }
        #expect(tr("Nothing on the shelf") == "Raf boş", "the Turkish file is read")
        TestClock.set()
        let host = FakeHost()
        host.fakeSources()
        let board = host.fakeBoard()
        host.fakeVolumes()
        host.keep("notes.json", NotesTab.some)

        let clip = ClipboardPanel(host: host)
        clip.start()
        for text in ["Sevgili Bayan Okafor, teklifiniz için teşekkürler.", "https://example.org/sayfa"] {
            board.copy(PasteboardContent(text: text))
            clip.look()
        }
        board.copy(PasteboardContent(files: ["\(FakeSources.home)/Documents/fatura.pdf", "\(FakeSources.home)/Documents/ek.pdf"]))
        clip.look()

        let search = SearchPanel(host: host)
        let widgets = WidgetsPanel(host: host)
        widgets.start()
        let off = FakeHost(config: "[clipboard]\nenabled = false\n")
        // Hosts are kept here: a tab doesn't keep its host alive.
        let none = FakeHost(config: "[ai]\nshow = [\"none\"]\n")
        let panels: [(String, Panel)] = [
            ("notes", NotesPanel(host: host)), ("todo", TodoPanel(host: host)), ("calendar", CalendarPanel(host: host)),
            ("search", search), ("ai", AIPanel(host: none)), ("shelf", ShelfPanel(host: host)),
            ("clipboard", clip), ("clipboard-off", ClipboardPanel(host: off)), ("widgets", widgets),
        ]
        for (name, panel) in panels {
            panel.opened()
            Draw.panel(panel, "tr/\(name)")
            Draw.panel(panel, "tr/\(name)-narrow", w: Draw.narrow.w)
        }
        search.fieldChanged("search.q", "ekran")
        search.later.flush()
        Draw.panel(search, "tr/search-results-narrow", w: Draw.narrow.w)
        #expect((search.debugState()["results"] as? [String])?.contains("page:Displays") == true, "found by its Turkish name, Ekranlar")
        widgets.act(Action("timer.start"))
        Draw.panel(widgets, "tr/widgets-running-narrow", w: Draw.narrow.w)
        widgets.act(Action("timer.pause"))
        Draw.panel(widgets, "tr/widgets-paused-narrow", w: Draw.narrow.w)
        widgets.stop()
        clip.stop()
    }
}
