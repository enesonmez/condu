import Foundation
import Testing
@testable import ConduCore

@Suite struct PopupQueueTests {
    let volume = Popup(kind: .level(0.4), symbols: ["speaker.wave.2"], title: "Volume", key: "volume")
    let reminder = Popup(kind: .message, symbols: ["bell"], title: "Stand-up", body: "now", canWait: true)

    @Test func aPopupShowsAndEndsAfterItsTime() {
        var q = PopupQueue()
        let r1 = q.push(volume, nowMs: 1000, busy: false)
        #expect(r1)
        #expect(q.current == volume)
        let r2 = q.tick(nowMs: 1500, durationMs: 1000, busy: false)
        #expect(!r2)
        #expect(q.msLeft(nowMs: 1500, durationMs: 1000) == 500)
        let r3 = q.tick(nowMs: 2000, durationMs: 1000, busy: false)
        #expect(r3)
        #expect(q.current == nil)
        #expect(q.msLeft(nowMs: 2000, durationMs: 1000) == nil)
    }

    @Test func textStaysLongerThanALevel() {
        var q = PopupQueue()
        q.push(reminder, nowMs: 0, busy: false)
        let r4 = q.tick(nowMs: 2500, durationMs: 1000, busy: false)
        #expect(!r4)
        let r5 = q.tick(nowMs: 3000, durationMs: 1000, busy: false)
        #expect(r5)
    }

    @Test func everyStepOfTheVolumeReplacesTheLastAndStartsItsTimeAgain() {
        var q = PopupQueue()
        q.push(volume, nowMs: 0, busy: false)
        var louder = volume
        louder.kind = .level(0.5)
        let r6 = q.push(louder, nowMs: 800, busy: false)
        #expect(r6)
        #expect(q.current == louder)
        let r7 = q.tick(nowMs: 1200, durationMs: 1000, busy: false)
        #expect(!r7)
    }

    @Test func whileTheIslandIsOpenALevelIsDroppedAndAReminderWaits() {
        var q = PopupQueue()
        let r8 = q.push(volume, nowMs: 0, busy: true)
        #expect(!r8)
        let r9 = q.push(reminder, nowMs: 0, busy: true)
        #expect(!r9)
        #expect(q.current == nil)
        #expect(q.waiting == [reminder])
        let r10 = q.tick(nowMs: 10, durationMs: 1000, busy: false)
        #expect(r10)
        #expect(q.current == reminder)
    }

    @Test func overAnAppInFullScreenOnlyTheAnswerToAKeyShows() {
        var q = PopupQueue(), answer = volume
        answer.overFullscreen = true
        let dropped = q.push(volume, nowMs: 0, busy: true, onlyFullscreen: true)
        let waits = q.push(reminder, nowMs: 0, busy: true, onlyFullscreen: true)
        #expect(!dropped && !waits && q.current == nil)
        let shown = q.push(answer, nowMs: 0, busy: true, onlyFullscreen: true)
        #expect(shown && q.current == answer)
        let early = q.tick(nowMs: 500, durationMs: 1000, busy: true, onlyFullscreen: true)
        #expect(!early && q.current == answer)
        let over = q.tick(nowMs: 1000, durationMs: 1000, busy: true, onlyFullscreen: true)
        #expect(over && q.current == nil && q.waiting == [reminder], "what waits goes on waiting")
        // Anything else in the way (the Mac is locked, the island paused) ends it.
        q.push(answer, nowMs: 2000, busy: true, onlyFullscreen: true)
        let cut = q.tick(nowMs: 2100, durationMs: 1000, busy: true)
        #expect(cut && q.current == nil)
        let refused = q.push(answer, nowMs: 2200, busy: true)
        #expect(!refused)
    }

    @Test func aReminderIsNotPushedAsideByTheVolume() {
        var q = PopupQueue()
        q.push(reminder, nowMs: 0, busy: false)
        let r11 = q.push(volume, nowMs: 100, busy: false)
        #expect(!r11)
        #expect(q.current == reminder)
    }

    @Test func twoRemindersShowOneAfterTheOther() {
        var q = PopupQueue()
        let second = Popup(kind: .message, symbols: ["bell"], title: "Call mum", canWait: true)
        q.push(reminder, nowMs: 0, busy: false)
        let r12 = q.push(second, nowMs: 10, busy: false)
        #expect(!r12)
        let r13 = q.tick(nowMs: 3000, durationMs: 1000, busy: false)
        #expect(r13)
        #expect(q.current == second)
    }

    @Test func aReminderCutShortByOpeningComesBack() {
        var q = PopupQueue()
        q.push(reminder, nowMs: 0, busy: false)
        let r14 = q.tick(nowMs: 100, durationMs: 1000, busy: true)
        #expect(r14)
        #expect(q.current == nil)
        let r15 = q.tick(nowMs: 5000, durationMs: 1000, busy: false)
        #expect(r15)
        #expect(q.current == reminder)
    }

    @Test func noMoreThanAFewWait() {
        var q = PopupQueue()
        for i in 0..<30 { q.push(Popup(kind: .message, symbols: [], title: "r\(i)", canWait: true), nowMs: 0, busy: true) }
        #expect(q.waiting.count == PopupQueue.waitingMost)
        #expect(q.waiting.last?.title == "r29")
    }

    @Test func noMoreThanAFewWaitBehindTheOneThatShows() {
        var q = PopupQueue()
        q.push(reminder, nowMs: 0, busy: false)
        for i in 0..<30 { q.push(Popup(kind: .message, symbols: [], title: "r\(i)", canWait: true), nowMs: 0, busy: false) }
        #expect(q.current == reminder && q.waiting.count == PopupQueue.waitingMost)
        // Said again while it waits: once is enough.
        q.push(Popup(kind: .message, symbols: [], title: "r29", body: "newer", canWait: true), nowMs: 0, busy: false)
        #expect(q.waiting.filter { $0.title == "r29" }.map(\.body) == ["newer"])
    }

    @Test func aClickTakesItAway() {
        var q = PopupQueue()
        q.push(reminder, nowMs: 0, busy: false)
        q.dismiss()
        #expect(q.current == nil)
    }
}

@Suite struct LaunchOptionsTests {
    @Test func nothingMeansTheNormalApp() {
        let o = LaunchOptions.parse([])
        #expect(o.dataDir == nil && o.e2eSocket == nil && !o.openSettings && !o.showVersion && !o.showHelp && o.unknown.isEmpty)
    }

    @Test func everyOptionIsRead() {
        let o = LaunchOptions.parse(["--data-dir", "/tmp/x", "--e2e", "/tmp/x/s", "--settings"])
        #expect(o.dataDir == "/tmp/x")
        #expect(o.e2eSocket == "/tmp/x/s")
        #expect(o.openSettings)
        #expect(LaunchOptions.parse(["-v"]).showVersion)
        #expect(LaunchOptions.parse(["--help"]).showHelp)
    }

    /// "Restart Condu" starts the new one while the old one still runs: the new one is told which one that is.
    @Test func aRestartedOneKnowsWhichOneItReplaces() {
        let o = LaunchOptions.parse(["--data-dir", "/tmp/x", "--replaces", "4321"])
        #expect(o.replaces == 4321 && o.dataDir == "/tmp/x" && o.unknown.isEmpty)
        #expect(LaunchOptions.parse([]).replaces == nil)
        #expect(LaunchOptions.parse(["--replaces"]).unknown == ["--replaces"])
        #expect(LaunchOptions.parse(["--replaces", "me"]).unknown == ["--replaces"])
    }

    @Test func whatIsNotKnownIsNamed() {
        #expect(LaunchOptions.parse(["--frobnicate"]).unknown == ["--frobnicate"])
        #expect(LaunchOptions.parse(["--data-dir"]).unknown == ["--data-dir"])
    }

    @Test func aMissingValueDoesNotSwallowTheNextOption() {
        let folder = LaunchOptions.parse(["--data-dir", "--settings"])
        #expect(folder.dataDir == nil)
        #expect(folder.unknown == ["--data-dir"])
        #expect(folder.openSettings)
        let socket = LaunchOptions.parse(["--e2e", "--settings"])
        #expect(socket.e2eSocket == nil)
        #expect(socket.unknown == ["--e2e"])
        #expect(socket.openSettings)
    }

    @Test func whatMacOSAddsIsLeftAlone() {
        #expect(LaunchOptions.parse(["-NSDocumentRevisionsDebugMode", "YES", "-psn_0_12345", "-AppleLanguages", "(tr)"]).unknown.isEmpty)
    }
}

@Suite struct SettingsModelTests {
    @Test func everyRowHasItsOwnIdAndAValue() {
        // (The two keys stand twice: with the other keys, and with what else their tab can be set to.)
        let rows = SettingsModel.pages().flatMap(\.rows), twice = Dictionary(grouping: rows, by: \.id).filter { $0.value.count > 1 }
        #expect(Set(twice.keys) == ["search.hotkey", "screenshots.hotkey"] && twice.values.allSatisfy { $0.count == 2 && $0.allSatisfy { $0.control == .keys } })
        let values = SettingsModel.values(Config())
        for row in rows where row.table != SettingsModel.actionTable && row.table != SettingsModel.permissionTable {
            #expect(values[row.id] != nil, "no value for \(row.id)")
        }
    }

    @Test func updatesHaveASwitchThatIsOffAndAButton() throws {
        #expect(SettingsModel.values(Config())["general.updates"] == .bool(false))
        #expect(try #require(SettingsModel.row("general.updates")).control == .toggle)
        #expect(try #require(SettingsModel.row("action.update")).control == .button(title: "Look now"))
    }

    @Test func aSettingSaysWhichPermissionItNeedsAndWhetherItIsThere() throws {
        func line(_ id: String, _ on: Bool, _ p: Permission) throws -> NeedLine? {
            SettingsModel.line(try #require(SettingsModel.row(id)), .bool(on), { _ in p })
        }
        // Nothing happens without it: said, with the way to it.
        let caps = try #require(try line("popups.caps_lock", true, .refused))
        #expect(caps == NeedLine(mark: .missing, text: "Needs a permission from macOS: \(Need.accessibility.title)", button: "Open System Settings…"))
        #expect(try line("popups.caps_lock", true, .allowed) == NeedLine(mark: .good, text: "\(Need.accessibility.title) is allowed", button: nil))
        // Switched off, nothing is missing.
        let off = try #require(try line("popups.caps_lock", false, .refused))
        #expect(off.mark == .plain && off.button == nil && off.text == caps.text)
        // It works without it, only without the name; macOS can still be made to ask.
        let wifi = try #require(try line("popups.wifi", true, .unasked))
        #expect(wifi.mark == .plain && wifi.button == "Allow…" && wifi.text.contains("Location"))
        #expect(try line("popups.volume", true, .refused) == nil, "needs none")
        // A key that is set needs it, an empty one doesn't.
        let key = try #require(SettingsModel.row("screenshots.hotkey"))
        #expect(SettingsModel.line(key, .string("ctrl+shift+4"), { _ in .refused })?.mark == .missing)
        #expect(SettingsModel.line(key, .string(""), { _ in .refused })?.button == nil)
    }

    @Test func thePermissionsPageListsEachOfThem() {
        let rows = SettingsModel.pages().first { $0.id == "permissions" }?.rows.filter { $0.table == SettingsModel.permissionTable } ?? []
        #expect(rows.compactMap(\.needs) == Need.allCases)
        let used = Set(SettingsModel.pages().flatMap(\.rows).compactMap(\.needs))
        #expect(used == Set(Need.allCases))
        #expect(NeedLine.listed(.location, .allowed) == NeedLine(mark: .good, text: "Allowed", button: nil))
        #expect(NeedLine.listed(.location, .unasked).button == "Allow…")
        #expect(NeedLine.listed(.accessibility, .refused) == NeedLine(mark: .missing, text: "Not allowed", button: "Open System Settings…"))
        #expect(NeedLine.listed(.location, .unknown).button == nil, "macOS tells in a moment")
        #expect(NeedLine.listed(.music, .unknown).mark == .plain && NeedLine.listed(.fullDisk, .unknown).text != NeedLine.listed(.music, .unknown).text)
    }

    @Test func aChoiceShowsTheValueTheConfigHas() {
        let values = SettingsModel.values(Config())
        for row in SettingsModel.pages().flatMap(\.rows) {
            guard case .choice(let choices) = row.control, case .string(let s)? = values[row.id] else { continue }
            #expect(choices.contains { $0.value == s }, "\(row.id) has \(s), which is not one of its choices")
        }
    }

    @Test func everyEditIsAcceptedByTheConfig() {
        // Writing a row's own value back must give a config.toml without problems.
        let config = Config()
        let values = SettingsModel.values(config)
        var text = ""
        for row in SettingsModel.pages().flatMap(\.rows) {
            guard let value = values[row.id], let edit = SettingsModel.edit(row, value, config: config) else { continue }
            text = ConfigEdit.set(text, table: edit.table, key: edit.key, value: edit.literal)
        }
        let (parsed, problems) = Config.parse(text)
        #expect(problems.isEmpty, "\(problems)")
        #expect(SettingsModel.values(parsed) == values)
    }

    @Test func switchingATabOffAndOnKeepsTheOrder() throws {
        var config = Config()
        let row = try #require(SettingsModel.row("tabs.todo"))
        let off = try #require(SettingsModel.edit(row, .bool(false), config: config))
        #expect(off.table == "" && off.key == "panels")
        config = Config.parse(ConfigEdit.set("", table: off.table, key: off.key, value: off.literal)).0
        #expect(!config.panelOrder.contains(.todo))
        #expect(config.panelOrder.count == PanelID.allCases.count - 1)
        let on = try #require(SettingsModel.edit(row, .bool(true), config: config))
        config = Config.parse(ConfigEdit.set("", table: on.table, key: on.key, value: on.literal)).0
        #expect(config.panelOrder == PanelID.standard)
    }

    @Test func eachTabHasAPageOfItsOwnAndTheRestAreListed() {
        let pages = SettingsModel.pages()
        #expect(pages.compactMap(\.tab) == PanelID.standard && pages.filter { $0.tab == nil }.map(\.id) == ["general", "island", "tabs", "popups", "keys", "permissions", "about"])
        #expect(Set(pages.map(\.id)).count == pages.count)
        for page in pages where page.id != SettingsModel.tabsPage {
            #expect(!page.boxes.isEmpty && page.boxes.allSatisfy { !$0.rows.isEmpty }, "\(page.id)")
        }
    }

    /// Sizes that do nothing are not shown: which do depends on the shape and on the Mac's screens.
    @Test func aSizeThatDoesNothingIsLeftOut() {
        var config = Config()
        #expect(SettingsModel.idle(config, notched: false) == ["island.top_offset", "general.fixed_screen"])
        #expect(SettingsModel.idle(config, notched: true).isSuperset(of: ["island.collapsed_w", "island.collapsed_h", "island.slim_w", "island.slim_h", "island.top_offset"]))
        // It is as the island has it: on a notch they change nothing, without one they do.
        let notch = ScreenInfo(id: "n", width: 1470, height: 956, notchX: 645, notchWidth: 180, notchHeight: 32, menuBarHeight: 32), plain = ScreenInfo(id: "p", width: 1920, height: 1080, menuBarHeight: 0)
        var other = config.island
        (other.collapsedW, other.collapsedH, other.slimW, other.slimH, other.topOffset) = (300, 28, 200, 9, 40)
        for size in SizeClass.allCases where size.isClosed {
            #expect(Placement.layout(notch, other, size) == Placement.layout(notch, config.island, size), "\(size)")
        }
        #expect(Placement.layout(plain, other, .collapsed) != Placement.layout(plain, config.island, .collapsed))
        config.island.shape = .floating
        #expect(SettingsModel.idle(config, notched: true) == ["general.fixed_screen"])
        config.general.follow = .fixed
        #expect(SettingsModel.idle(config, notched: true).isEmpty, "now a screen can be picked")
    }

    @Test func buttonsAreNotWritten() throws {
        let row = try #require(SettingsModel.row("action.open-data"))
        #expect(SettingsModel.edit(row, .bool(true), config: Config()) == nil)
    }

    @Test func slidersWriteWholeNumbers() throws {
        let row = try #require(SettingsModel.row("island.expanded_w"))
        #expect(SettingsModel.edit(row, .number(612.4), config: Config())?.literal == "612")
    }

    @Test func aNumberThatMayBeLeftOutIsWrittenAsOneAndEmptiedAgain() throws {
        let row = try #require(SettingsModel.row("widgets.latitude"))
        func read(_ typed: String) throws -> (Double?, Int) {
            let edit = try #require(SettingsModel.edit(row, .string(typed), config: Config()))
            let (c, problems) = Config.parse(ConfigEdit.set("[widgets]\nlatitude = 1\n", table: edit.table, key: edit.key, value: edit.literal))
            return (c.widgets.latitude, problems.count)
        }
        for (typed, wanted) in [("38.72", 38.72), ("-9,14", -9.14), ("41", 41), ("", nil)] as [(String, Double?)] {
            let (n, problems) = try read(typed)
            #expect(n == wanted && problems == 0, "\(typed)")
        }
        for typed in ["north", "91", "nan", "inf", "38.72, -9.14"] {
            let problems = try read(typed).1
            #expect(problems == 1, "\(typed) is refused")
        }
    }

    @Test func theAssistantsAreSwitchedOffDownToTheLastAndOnAgain() throws {
        var config = Config()
        func set(_ id: String, _ on: Bool) throws {
            let row = try #require(SettingsModel.row("assistant.\(id)"))
            let edit = try #require(SettingsModel.edit(row, .bool(on), config: config))
            #expect(edit.table == "ai" && edit.key == "show")
            let (next, problems) = Config.parse("[ai]\nshow = \(edit.literal)\n")
            #expect(problems.isEmpty)
            config = next
        }
        func on() -> [String] {
            let values = SettingsModel.values(config)
            return AILinks.all.map(\.id).filter { values["assistant.\($0)"] == .bool(true) }
        }
        let all = AILinks.all.map(\.id)
        try set("claude", false)
        #expect(on() == all.filter { $0 != "claude" })
        try set("claude", true)
        #expect(config.ai.show.isEmpty, "all of them: also those a later version brings")
        for id in all { try set(id, false) }
        #expect(on().isEmpty)
        try set("poe", true)
        #expect(config.ai.show == ["poe"] && on() == ["poe"])
    }

    @Test func aMutedAppHasARowUntilItIsSwitchedOff() throws {
        let config = Config.parse("[notifications]\nmute = [\"Mail\", \"Say \\\"hi\\\"\", \"mail\"]\n").0
        let rows = SettingsModel.pages(config).flatMap(\.rows).filter { $0.table == SettingsModel.mutedTable }
        #expect(rows.map(\.label) == ["Mail", "Say \"hi\""] && SettingsModel.row("muted.Mail") == nil)
        let mail = try #require(SettingsModel.row("muted.Mail", config))
        #expect(SettingsModel.edit(mail, .bool(false), config: config)?.literal == #"["Say \"hi\""]"#, "however it is written")
    }

    /// Keys without a row, each for a reason. A new key needs a row in `SettingsModel.pages`, or a line here.
    static let setElsewhere: Set<String> = [
        // The tabs remember them when the user clicks there.
        "taskmgr.sort", "wallpapers.section",
        // Lists of the user's own making, written by hand.
        "ai.apps", "themes",
        // Where the project's updates are published: set by whoever builds Condu, not by its user.
        "update.feed",
    ]

    @Test func everyKeyOfTheFileHasARowOrAReasonNotTo() {
        func asked(_ text: String) -> Set<String> {
            let problems = ProblemList()
            _ = Config.read(text, problems)
            return problems.asked
        }
        // What is asked for in a table shows only when the file has it.
        var keys: Set<String> = []
        for top in asked("") {
            let inner = asked("[\(top)]\n").filter { $0.hasPrefix(top + ".") }
            keys.formUnion(inner.isEmpty ? [top] : inner)
        }
        #expect(keys.isSuperset(of: ["theme", "panels", "island.idle", "ai.show", "update.feed"]))

        var config = Config()
        config.notifications.mute = ["Mail"]
        let values = SettingsModel.values(config)
        let rows = Set(SettingsModel.pages(config).flatMap(\.rows).compactMap { row in
            values[row.id].flatMap { SettingsModel.edit(row, $0, config: config) }.map { $0.table.isEmpty ? $0.key : "\($0.table).\($0.key)" }
        })
        #expect(keys.subtracting(rows) == Self.setElsewhere)
        #expect(rows.isSubset(of: keys), "a row for a key the file doesn't know")
    }

    /// A slider offers all the file takes and nothing it refuses.
    @Test func everySliderGoesAsFarAsTheFileDoes() throws {
        for row in SettingsModel.pages().flatMap(\.rows) {
            guard case .slider(let lo, let hi, let step, _) = row.control else { continue }
            func problems(_ n: Double) throws -> Int {
                let edit = try #require(SettingsModel.edit(row, .number(n), config: Config()))
                return Config.parse(ConfigEdit.set("", table: edit.table, key: edit.key, value: edit.literal)).1.count
            }
            #expect(try problems(lo) == 0 && problems(hi) == 0, "\(row.id) offers what the file refuses")
            #expect(try problems(lo - 1) == 1 && problems(hi + 1) == 1, "the file takes more than \(row.id) offers")
            // The window sets multiples of the step: both ends have to be one.
            #expect(lo.remainder(dividingBy: step) == 0 && hi.remainder(dividingBy: step) == 0, "\(row.id) can't reach its ends")
        }
    }
}
