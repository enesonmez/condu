import Foundation
import Testing
@testable import ConduCore

@Suite struct TOMLTests {
    @Test func tablesValuesAndListsAreRead() throws {
        let t = try TOML.parse("""
        theme = "glass"   # the colours
        panels = ["music", "notes",
                  "todo"]
        [island]
        expanded_w = 600
        opacity = 80.5
        hide_in_fullscreen = false
        [themes.mine]
        tint = '#112233'
        """)
        #expect(t["theme"] == .string("glass"))
        #expect(t["panels"] == .array([.string("music"), .string("notes"), .string("todo")]))
        let island = try #require(t["island"]?.table)
        #expect(island["expanded_w"] == .int(600))
        #expect(island["opacity"] == .double(80.5))
        #expect(island["hide_in_fullscreen"] == .bool(false))
        #expect(t["themes"]?.table?["mine"]?.table?["tint"] == .string("#112233"))
    }

    @Test func listsOfTablesKeepTheirOrder() throws {
        let t = try TOML.parse("""
        [[ai.apps]]
        name = "One"
        target = "https://one.example"
        [[ai.apps]]
        name = "Two"
        target = "/Applications/Two.app"
        """)
        let apps = try #require(t["ai"]?.table?["apps"]?.array)
        #expect(apps.count == 2)
        #expect(apps[1].table?["name"] == .string("Two"))
    }

    @Test func aHashInsideQuotesIsNotAComment() throws {
        let t = try TOML.parse(##"tint = "#AABBCC" # dark"##)
        #expect(t["tint"] == .string("#AABBCC"))
    }

    @Test func escapesInTextAreUnderstood() throws {
        let t = try TOML.parse(#"a = "one\ntwo \"q\" ç""#)
        #expect(t["a"] == .string("one\ntwo \"q\" ç"))
    }

    @Test func mistakesSayWhichLine() {
        #expect(throws: TOMLError.self) { try TOML.parse("a = 1\nb = hello") }
        do { _ = try TOML.parse("a = 1\nb = hello") } catch let e as TOMLError { #expect(e.line == 2) } catch {}
        #expect(throws: TOMLError.self) { try TOML.parse("a = 1\na = 2") }
        #expect(throws: TOMLError.self) { try TOML.parse("just words") }
        #expect(throws: TOMLError.self) { try TOML.parse("a = \"no end") }
        #expect(throws: TOMLError.self) { try TOML.parse("a = " + String(repeating: "[", count: 100_000)) }
    }

    @Test(arguments: ["a =", "= 1", "[a", "[[a]", "[]", "a = [1 2]", #"a = "\q""#, #"a = "\uD800""#, "a = 1 2", "a = nan", "[a]\n[[a]]", "a = 1\n[a]"])
    func whatIsNoTOMLIsAnError(_ text: String) {
        #expect(throws: TOMLError.self) { try TOML.parse(text) }
    }
}

@Suite struct ConfigTests {
    @Test func anEmptyFileMeansAllDefaults() {
        let (c, problems) = Config.parse("")
        #expect(problems.isEmpty)
        #expect(c == Config())
        #expect(c.theme == "petrol")
        #expect(c.panelOrder == PanelID.allCases)
        #expect(c.island.expandedW == 660)
        #expect(c.general.startAtLogin == false)
    }

    @Test func whatReachesOutOrKeepsSecretsStartsSwitchedOff() {
        let c = Config()
        #expect(c.general.startAtLogin == false && c.general.updates == false)
        #expect(NetRules.allowed(c.update.feed), "an address that can't be asked would keep every Condu from its updates")
        #expect(c.notifications.system == false && c.clipboard.keepPrivate == false)
        #expect(c.music.lyrics == false && c.wallpapers.daily == false && c.popups.wifi == false)
    }

    @Test func unknownKeysAreReportedAndTheRestIsUsed() {
        let (c, problems) = Config.parse("""
        [island]
        expanded_w = 700
        expnded_h = 300
        [nonsense]
        a = 1
        """)
        #expect(c.island.expandedW == 700)
        #expect(problems.map(\.key).sorted() == ["island.expnded_h", "nonsense"])
    }

    @Test func wrongValuesFallBackAndAreReported() {
        let (c, problems) = Config.parse("""
        [island]
        idle = "sleeping"
        expanded_w = 90
        hover_delay_ms = "soon"
        """)
        #expect(c.island.idle == .auto)
        #expect(c.island.expandedW == 520, "kept inside its limits")
        #expect(c.island.hoverDelayMs == 250)
        #expect(problems.count == 3)
    }

    @Test func aNumberThatMayBeLeftOutStaysUnsetWhenItIsNoNumber() {
        let (opaque, one) = Config.parse("[island]\nopacity = \"80\"\n")
        #expect(opaque.island.opacity == nil)
        #expect(one.map(\.key) == ["island.opacity"])
        let (placed, two) = Config.parse("[widgets]\nlatitude = \"x\"\n")
        #expect(placed.widgets.latitude == nil)
        #expect(two.map(\.key) == ["widgets.latitude"])
    }

    @Test func aNumberFarTooBigIsKeptInsideItsLimitsToo() {
        let (c, problems) = Config.parse("[island]\nexpanded_w = 99999999999999999999\n[widgets]\nlatitude = -1e300\n")
        #expect(c.island.expandedW == 1200 && c.widgets.latitude == -90)
        #expect(problems.map(\.message) == ["1e+20 is outside 520 to 1200", "-1e+300 is outside -90 to 90"])
    }

    @Test func aBrokenFileGivesDefaultsAndOneProblem() {
        let (c, problems) = Config.parse("[island\nidle = 3")
        #expect(c == Config())
        #expect(problems.count == 1)
    }

    @Test func aThemeThatIsNotThereIsReported() {
        let (c, problems) = Config.parse(#"theme = "neon""#)
        #expect(c.theme == "petrol")
        #expect(problems.first?.key == "theme")
    }

    @Test func whoeverHasPickedNoThemeGetsLimeOnPetrol() {
        let theme = Config().resolvedTheme()
        #expect(theme.tint == RGBA(0x0E, 0x26, 0x2B) && theme.accent == RGBA(0xD3, 0xF2, 0x4B) && theme.backdrop == .solid)
        // The default's name before 0.3.0 still stands in some files.
        let (old, problems) = Config.parse(#"theme = "auto""#)
        #expect(old.resolvedTheme() == theme && problems.isEmpty)
    }

    @Test func theLightThemeHasAnAccentThatCanBeReadAndStillFollowsTheMacs() {
        var c = Config()
        c.theme = "light"
        #expect(c.resolvedTheme().accent == Theme.lightAccent)
        c.general.systemAccent = true
        #expect(c.resolvedTheme(systemAccent: RGBA(1, 2, 3)).accent == RGBA(1, 2, 3))
        c.theme = "ocean"
        #expect(c.resolvedTheme(systemAccent: RGBA(1, 2, 3)).accent != RGBA(1, 2, 3), "one with a colour of its own keeps it")
    }

    @Test func theUsersOwnThemesAreRead() {
        let (c, problems) = Config.parse("""
        theme = "mine"
        [themes.mine]
        backdrop = "solid"
        tint = "#101820"
        accent = "#FF8800"
        """)
        #expect(problems.isEmpty)
        let t = c.resolvedTheme()
        #expect(t.tint == RGBA(0x10, 0x18, 0x20))
        #expect(t.accent == RGBA(0xFF, 0x88, 0))
    }

    @Test func opacityMakesAnyThemeThatSolid() {
        var c = Config()
        c.theme = "black"
        c.island.opacity = 50
        let t = c.resolvedTheme()
        #expect(t.backdrop == .glass)
        #expect(t.opacity == 50)
        c.island.opacity = 100
        #expect(c.resolvedTheme().backdrop == .solid)
        c.island.opacity = 5
        #expect(c.resolvedTheme().opacity == 20, "never less than readable")
    }

    @Test func theSystemAccentOnlyReplacesTheStandardOne() {
        var c = Config()
        c.general.systemAccent = true
        let pink = RGBA(0xFF, 0x2D, 0x55)
        c.theme = "glass"
        #expect(c.resolvedTheme(systemAccent: pink).accent == pink)
        c.theme = "ocean"
        #expect(c.resolvedTheme(systemAccent: pink).accent == RGBA(0x66, 0xCC, 0xFF))
    }

    @Test func coloursAreReadWithAndWithoutAlpha() {
        #expect(RGBA(hex: "#1C1C1E") == RGBA(0x1C, 0x1C, 0x1E, 0xFF))
        #expect(RGBA(hex: "#1C1C1E80") == RGBA(0x1C, 0x1C, 0x1E, 0x80))
        #expect(RGBA(hex: "1C1C1E") == nil)
        #expect(RGBA(hex: "#12") == nil)
        #expect(RGBA(0x1C, 0x1C, 0x1E, 0x80).hex == "#1C1C1E80")
    }

    @Test func panelsKeepTheirOrderWithoutUnknownsOrDuplicates() {
        #expect(PanelID.order(["notes", "Music", "bogus", "notes"]) == [.notes, .music])
        #expect(PanelID.with(["music", "notes"], adding: .calendar) == ["music", "calendar", "notes"])
    }

    @Test func aTabWrittenWithACapitalCanBeSwitchedOffAndComesOnce() throws {
        let c = Config.parse(#"panels = ["Music", "notes"]"#).0
        let music = try #require(SettingsModel.row("\(SettingsModel.tabsTable).music"))
        #expect(SettingsModel.edit(music, .bool(false), config: c)?.literal == #"["notes"]"#)
        #expect(SettingsModel.edit(music, .bool(true), config: c)?.literal == #"["music", "notes"]"#)
    }
}

@Suite struct ConfigEditTests {
    let text = """
    # my settings
    theme = "glass"

    [island]
    # how wide
    expanded_w = 560   # default
    idle = "clock"

    [popups]
    volume = true
    """

    @Test func aValueIsReplacedAndEverythingElseStays() {
        let out = ConfigEdit.set(text, table: "island", key: "idle", value: "\"hidden\"")
        #expect(out.contains("idle = \"hidden\""))
        #expect(out.contains("# my settings"))
        #expect(out.contains("# how wide"))
        #expect(out.contains("expanded_w = 560   # default"))
        #expect(Config.parse(out).0.island.idle == .hidden)
    }

    @Test func aNewKeyGoesToTheEndOfItsTable() {
        let out = ConfigEdit.set(text, table: "island", key: "slim_h", value: "4")
        let lines = out.components(separatedBy: "\n")
        let at = try! #require(lines.firstIndex(of: "slim_h = 4"))
        #expect(lines[at - 1] == "idle = \"clock\"")
        #expect(Config.parse(out).0.island.slimH == 4)
    }

    @Test func aTopLevelKeyGoesBeforeTheFirstTable() {
        let out = ConfigEdit.set("[island]\nidle = \"clock\"\n", table: "", key: "theme", value: "\"black\"")
        #expect(out.hasPrefix("theme = \"black\"\n[island]"))
        #expect(Config.parse(out).0.theme == "black")
    }

    @Test func aMissingTableIsAddedAtTheEnd() {
        let out = ConfigEdit.set(text, table: "music", key: "lyrics", value: "true")
        #expect(out.hasSuffix("[music]\nlyrics = true\n"))
        #expect(Config.parse(out).0.music.lyrics)
        #expect(ConfigEdit.set("", table: "music", key: "lyrics", value: "true") == "[music]\nlyrics = true\n")
    }

    @Test func aListOverSeveralLinesIsReplacedWhole() {
        let src = "panels = [\n  \"music\",\n  \"notes\",\n]\ntheme = \"glass\"\n"
        let out = ConfigEdit.set(src, table: "", key: "panels", value: ConfigEdit.literal(["todo"]))
        #expect(out == "panels = [\"todo\"]\ntheme = \"glass\"\n")
    }

    @Test func aKeyOfTheSameNameInAnotherTableIsLeftAlone() {
        let src = "[a]\nx = 1\n[b]\nx = 2\n"
        #expect(ConfigEdit.set(src, table: "b", key: "x", value: "3") == "[a]\nx = 1\n[b]\nx = 3\n")
    }

    @Test func textIsWrittenSoThatItReadsBackTheSame() throws {
        let odd = "a \"quoted\" \\ path\nwith a line"
        let t = try TOML.parse("k = " + ConfigEdit.literal(odd))
        #expect(t["k"] == .string(odd))
    }

    @Test func aWindowsLineEndInTextReadsBackTheSame() throws {
        #expect(try TOML.parse("k = " + ConfigEdit.literal("a\r\nb"))["k"] == .string("a\r\nb"))
    }

    @Test func aFileWithWindowsLineEndsKeepsThem() {
        let out = ConfigEdit.set("theme = \"black\"\r\n[island]\r\nidle = \"clock\"\r\n", table: "island", key: "idle", value: "\"hidden\"")
        #expect(out == "theme = \"black\"\r\n[island]\r\nidle = \"hidden\"\r\n")
        #expect(Config.parse(out).0.island.idle == .hidden)
    }
}

@Suite struct ConfigEditComments {
    @Test func aCommentAfterTheValueStays() {
        let out = ConfigEdit.set("theme = \"black\"  # dark, please\n", table: "", key: "theme", value: "\"forest\"")
        #expect(out == "theme = \"forest\"  # dark, please\n")
    }

    @Test func aHashInsideTheOldValueIsNotAComment() {
        let out = ConfigEdit.set("[themes.mine]\ntint = \"#AABBCC\"\n", table: "themes.mine", key: "tint", value: "\"#112233\"")
        #expect(out == "[themes.mine]\ntint = \"#112233\"\n")
    }

    @Test func aCommentAfterAListOverSeveralLinesStays() {
        let out = ConfigEdit.set("panels = [\n  \"notes\",\n  \"todo\",\n] # mine\n", table: "", key: "panels", value: "[\"todo\"]")
        #expect(out == "panels = [\"todo\"] # mine\n")
    }
}
