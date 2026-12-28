// Configuration: types, defaults and reading config.toml.
//
// The file is `<data folder>/config.toml`. Every key is optional; an empty
// file means "all defaults". Unknown keys and wrong values are reported and
// the default is used, so a typo never stops the island from starting. What
// becomes of a file that can't be used at all is up to `ConfigStore`.

import Foundation

public enum FollowMode: String { case follow, primary, fixed }

/// How the island meets the top edge. `auto` hangs from it: on a notch that
/// is the only shape that looks right, and without one it is the default too.
public enum Shape: String { case auto, hanging, floating }

/// What the closed island shows while nothing is going on.
public enum Idle: String {
    /// The clock, but the thin line where it could cover the menu bar's icons without Condu knowing.
    case auto
    case clock, line, pill, hidden

    /// `seesIcons`: whether Condu can make room for the menu bar's icons, or has no need to.
    public func resolved(seesIcons: Bool) -> Idle { self == .auto ? (seesIcons ? .clock : .line) : self }
}

public enum TempUnit: String { case auto, celsius, fahrenheit }

public enum SortBy: String { case cpu, memory }

public struct GeneralConfig: Equatable {
    public var startAtLogin = false
    public var updates = false
    public var showMenuIcon = true
    public var follow = FollowMode.follow
    public var fixedScreen: String?
    public var language = "system"
    public var systemAccent = false
}

public struct IslandConfig: Equatable {
    public var shape = Shape.auto
    public var collapsedW = 200.0
    public var collapsedH = 34.0
    public var expandedW = 560.0
    public var expandedH = 260.0
    public var radiusCollapsed = 17.0
    public var radiusExpanded = 28.0
    public var topOffset = 8.0
    public var collapseDelayMs = 350
    public var hoverDelayMs = 250
    public var hideInFullscreen = true
    public var idle = Idle.auto
    public var slimW = 120.0
    public var slimH = 6.0
    public var opacity: Double?
    public var musicLine = false
    public var musicTitle = false

    public init() {}
}

public struct PopupsConfig: Equatable {
    public init() {}

    public var volume = true
    public var mic = true
    public var capsLock = true
    public var bluetooth = true
    public var bluetoothGone = false
    public var notifications = true
    public var wifi = false
    public var power = true
    /// Takes the volume keys from macOS so its own popup doesn't show as well (needs Accessibility).
    public var takeVolumeKeys = true
    public var durationMs = 1500
}

public struct MusicConfig: Equatable {
    public var lyrics = false
    /// "auto", "music" or "spotify".
    public var player = "auto"
}

public struct AIApp: Equatable {
    public var name: String
    /// A web address, or the path of an app.
    public var target: String
    public init(name: String, target: String) {
        self.name = name
        self.target = target
    }
}

public struct AIConfig: Equatable {
    /// Names of the built-in assistants to show; empty means all.
    public var show: [String] = []
    public var apps: [AIApp] = []
}

public struct CalendarConfig: Equatable {
    /// Ten minutes before an event.
    public var eventReminders = true
    /// Five minutes before.
    public var eventFive = false
    /// When it starts.
    public var eventStart = true
    /// A sound with those and with the user's own reminders.
    public var sound = true
    /// 0 = as the region says, 1 = Sunday … 7 = Saturday.
    public var firstWeekday = 0
}

public struct ClipboardConfig: Equatable {
    public var enabled = true
    public var maxItems = 200
    public var maxImagesMB = 200
    /// Keep (sealed) what password managers mark as private.
    public var keepPrivate = false
}

public struct NotificationsConfig: Equatable {
    /// Read what macOS' Notification Centre holds (needs Full Disk Access).
    /// Off until the user switches it on: the first read touches a file macOS guards.
    public var system = false
    public var mute: [String] = []
}

public struct TaskMgrConfig: Equatable {
    public var sort = SortBy.cpu
}

public struct WidgetsConfig: Equatable {
    public var place = ""
    public var latitude: Double?
    public var longitude: Double?
    public var unit = TempUnit.auto
}

public struct WallpapersConfig: Equatable {
    public var daily = false
    public var section = "calm"
}

public struct SearchConfig: Equatable {
    public var hotkey = "alt+space"
    public var files = true
    /// The row of picked apps, while nothing is typed.
    public var apps = true
}

public struct ScreenshotsConfig: Equatable {
    public var hotkey = "ctrl+shift+4"
    public var sound = true
    /// Where screenshots are kept: a full path or one that starts with "~/". Empty: Pictures/Screenshots (`Tools.shotFolder`).
    public var folder = ""
    /// Each one goes on the clipboard too, ready to paste.
    public var copy = true
}

public struct UpdateConfig: Equatable {
    /// Where update.json is: GitHub's "latest" passes over a pre-release. Empty: never looks.
    public var feed = "https://github.com/enesonmez/condu/releases/latest/download/update.json"
}

public struct ConfigProblem: Equatable, CustomStringConvertible {
    public let key: String
    public let message: String
    /// It is the file as a whole that can't be used, not just this key.
    public var wholeFile = false
    public static let unreadable = ConfigProblem(
        key: "", message: "config.toml can't be read: it must be text saved as UTF-8, in a file you may open", wholeFile: true)
    public var description: String { key.isEmpty ? message : "\(key): \(message)" }
}

public struct Config: Equatable {
    public var theme = Theme.autoName
    public var panels: [String] = PanelID.standard.map(\.rawValue)
    public var general = GeneralConfig()
    public var island = IslandConfig()
    public var popups = PopupsConfig()
    public var music = MusicConfig()
    public var ai = AIConfig()
    public var calendar = CalendarConfig()
    public var clipboard = ClipboardConfig()
    public var notifications = NotificationsConfig()
    public var taskmgr = TaskMgrConfig()
    public var widgets = WidgetsConfig()
    public var wallpapers = WallpapersConfig()
    public var search = SearchConfig()
    public var screenshots = ScreenshotsConfig()
    public var update = UpdateConfig()
    /// The user's own themes, by name.
    public var themes: [String: Theme] = [:]

    public init() {}

    /// The tabs to show, in order.
    public var panelOrder: [PanelID] { PanelID.order(panels) }

    /// The colours to draw with. `notch` picks what "auto" means; `wallpaper`
    /// and `systemAccent` are what the Mac says, when it has been asked.
    public func resolvedTheme(notch: Bool, wallpaper: Theme? = nil, systemAccent: RGBA? = nil) -> Theme {
        let built = Theme.builtins(wallpaper: wallpaper)
        var name = theme
        if name == Theme.autoName { name = notch ? "black" : "glass" }
        let own = themes[name]
        var t = own ?? built.first(where: { $0.name == name })?.theme ?? Theme()
        // A theme that says its own accent keeps it.
        let hasOwnAccent = own != nil || (t.accent != Theme.defaultAccent)
        if general.systemAccent, !hasOwnAccent, let a = systemAccent { t.accent = a }
        if let o = island.opacity { t = t.withOpacity(o) }
        return t
    }

    // MARK: Reading

    public static func parse(_ text: String) -> (Config, [ConfigProblem]) {
        let problems = ProblemList()
        return (read(text, problems), problems.items)
    }

    /// (Internal, for the test that asks which keys there are.)
    static func read(_ text: String, _ problems: ProblemList) -> Config {
        var c = Config()
        let root: [String: TOMLValue]
        do {
            root = try TOML.parse(text)
        } catch let e as TOMLError {
            problems.items = [ConfigProblem(key: "", message: "config.toml, \(e.description)", wholeFile: true)]
            return c
        } catch {
            problems.items = [.unreadable]
            return c
        }

        let top = Reader(root, "", problems)
        c.theme = top.string("theme", c.theme)
        // Settings adds and takes out names as they are written here: "Music" is the tab "music".
        c.panels = top.strings("panels", c.panels).map { $0.lowercased() }

        top.table("general") { r in
            c.general.startAtLogin = r.bool("start_at_login", c.general.startAtLogin)
            c.general.updates = r.bool("updates", c.general.updates)
            c.general.showMenuIcon = r.bool("show_menu_icon", c.general.showMenuIcon)
            c.general.follow = r.choice("follow", c.general.follow)
            c.general.fixedScreen = r.optionalString("fixed_screen")
            c.general.language = r.string("language", c.general.language)
            c.general.systemAccent = r.bool("system_accent", c.general.systemAccent)
        }
        top.table("island") { r in
            c.island.shape = r.choice("shape", c.island.shape)
            c.island.collapsedW = r.number("collapsed_w", c.island.collapsedW, 110...600)
            c.island.collapsedH = r.number("collapsed_h", c.island.collapsedH, 20...80)
            c.island.expandedW = r.number("expanded_w", c.island.expandedW, Placement.openWidthMin...1200)
            c.island.expandedH = r.number("expanded_h", c.island.expandedH, 200...600)
            c.island.radiusCollapsed = r.number("radius_collapsed", c.island.radiusCollapsed, 0...60)
            c.island.radiusExpanded = r.number("radius_expanded", c.island.radiusExpanded, 0...60)
            c.island.topOffset = r.number("top_offset", c.island.topOffset, 0...200)
            c.island.collapseDelayMs = r.int("collapse_delay_ms", c.island.collapseDelayMs, 0...5000)
            c.island.hoverDelayMs = r.int("hover_delay_ms", c.island.hoverDelayMs, 0...5000)
            c.island.hideInFullscreen = r.bool("hide_in_fullscreen", c.island.hideInFullscreen)
            c.island.idle = r.choice("idle", c.island.idle)
            c.island.slimW = r.number("slim_w", c.island.slimW, 20...600)
            c.island.slimH = r.number("slim_h", c.island.slimH, Placement.slimHMin...Placement.slimHMax)
            c.island.opacity = r.optionalNumber("opacity", Theme.opacityMin...100)
            c.island.musicLine = r.bool("music_line", c.island.musicLine)
            c.island.musicTitle = r.bool("music_title", c.island.musicTitle)
        }
        top.table("popups") { r in
            c.popups.volume = r.bool("volume", c.popups.volume)
            c.popups.mic = r.bool("mic", c.popups.mic)
            c.popups.capsLock = r.bool("caps_lock", c.popups.capsLock)
            c.popups.bluetooth = r.bool("bluetooth", c.popups.bluetooth)
            c.popups.bluetoothGone = r.bool("bluetooth_gone", c.popups.bluetoothGone)
            c.popups.notifications = r.bool("notifications", c.popups.notifications)
            c.popups.wifi = r.bool("wifi", c.popups.wifi)
            c.popups.power = r.bool("power", c.popups.power)
            c.popups.takeVolumeKeys = r.bool("take_volume_keys", c.popups.takeVolumeKeys)
            c.popups.durationMs = r.int("duration_ms", c.popups.durationMs, 300...10000)
        }
        top.table("music") { r in
            c.music.lyrics = r.bool("lyrics", c.music.lyrics)
            c.music.player = r.string("player", c.music.player)
        }
        top.table("ai") { r in
            c.ai.show = r.strings("show", c.ai.show)
            c.ai.apps = r.tables("apps").compactMap { t in
                guard let name = t["name"]?.string, let target = t["target"]?.string, !name.isEmpty, !target.isEmpty else {
                    return nil
                }
                return AIApp(name: name, target: target)
            }
        }
        top.table("calendar") { r in
            c.calendar.eventReminders = r.bool("event_reminders", c.calendar.eventReminders)
            c.calendar.eventFive = r.bool("event_5_min", c.calendar.eventFive)
            c.calendar.eventStart = r.bool("event_start", c.calendar.eventStart)
            c.calendar.sound = r.bool("sound", c.calendar.sound)
            c.calendar.firstWeekday = r.int("first_weekday", c.calendar.firstWeekday, 0...7)
        }
        top.table("clipboard") { r in
            c.clipboard.enabled = r.bool("enabled", c.clipboard.enabled)
            c.clipboard.maxItems = r.int("max_items", c.clipboard.maxItems, 10...2000)
            c.clipboard.maxImagesMB = r.int("max_images_mb", c.clipboard.maxImagesMB, 0...2000)
            c.clipboard.keepPrivate = r.bool("keep_private", c.clipboard.keepPrivate)
        }
        top.table("notifications") { r in
            c.notifications.system = r.bool("system", c.notifications.system)
            c.notifications.mute = r.strings("mute", c.notifications.mute)
        }
        top.table("taskmgr") { r in
            c.taskmgr.sort = r.choice("sort", c.taskmgr.sort)
        }
        top.table("widgets") { r in
            c.widgets.place = r.string("place", c.widgets.place)
            c.widgets.latitude = r.optionalNumber("latitude", -90...90)
            c.widgets.longitude = r.optionalNumber("longitude", -180...180)
            c.widgets.unit = r.choice("unit", c.widgets.unit)
        }
        top.table("wallpapers") { r in
            c.wallpapers.daily = r.bool("daily", c.wallpapers.daily)
            c.wallpapers.section = r.choice("section", WallSection(rawValue: c.wallpapers.section) ?? .calm).rawValue
        }
        top.table("search") { r in
            c.search.hotkey = r.string("hotkey", c.search.hotkey)
            c.search.files = r.bool("files", c.search.files)
            c.search.apps = r.bool("apps", c.search.apps)
        }
        top.table("screenshots") { r in
            c.screenshots.hotkey = r.string("hotkey", c.screenshots.hotkey)
            c.screenshots.sound = r.bool("sound", c.screenshots.sound)
            c.screenshots.folder = r.folder("folder", c.screenshots.folder)
            c.screenshots.copy = r.bool("copy", c.screenshots.copy)
        }
        top.table("update") { r in
            c.update.feed = r.string("feed", c.update.feed)
        }
        top.table("themes") { r in
            for name in r.keys {
                r.table(name) { t in
                    var theme = Theme()
                    theme.backdrop = t.choice("backdrop", theme.backdrop)
                    theme.tint = t.colour("tint", theme.tint)
                    theme.text = t.colour("text", theme.text)
                    theme.subtext = t.colour("subtext", theme.subtext)
                    theme.accent = t.colour("accent", theme.accent)
                    c.themes[name] = theme
                }
            }
        }
        top.finish()

        if c.theme != Theme.autoName, !Theme.builtins().contains(where: { $0.name == c.theme }), c.themes[c.theme] == nil {
            problems.items.append(ConfigProblem(key: "theme", message: "there is no theme called \"\(c.theme)\""))
            c.theme = Theme.autoName
        }
        return c
    }
}

final class ProblemList {
    var items: [ConfigProblem] = []
    /// Every key that was looked for, there or not.
    var asked: Set<String> = []
}

/// Reads one table: every key asked for is marked, and what is left over at
/// the end is reported as unknown.
final class Reader {
    private let table: [String: TOMLValue]
    private let path: String
    private var used: Set<String> = []
    private let problems: ProblemList

    init(_ table: [String: TOMLValue], _ path: String, _ problems: ProblemList) {
        self.table = table
        self.path = path
        self.problems = problems
    }

    var keys: [String] { table.keys.sorted() }

    private func name(_ key: String) -> String { path.isEmpty ? key : "\(path).\(key)" }

    private func report(_ key: String, _ message: String) {
        problems.items.append(ConfigProblem(key: name(key), message: message))
    }

    private func take(_ key: String) -> TOMLValue? {
        used.insert(key)
        problems.asked.insert(name(key))
        return table[key]
    }

    func bool(_ key: String, _ fallback: Bool) -> Bool {
        guard let v = take(key) else { return fallback }
        guard let b = v.bool else { report(key, "expected true or false"); return fallback }
        return b
    }

    func string(_ key: String, _ fallback: String) -> String {
        guard let v = take(key) else { return fallback }
        guard let s = v.string else { report(key, "expected text in quotes"); return fallback }
        return s
    }

    /// A folder: empty, a full path, or one in the home folder ("~/Pictures").
    func folder(_ key: String, _ fallback: String) -> String {
        let s = string(key, fallback)
        guard s.isEmpty || s.hasPrefix("/") || s.hasPrefix("~/") else {
            report(key, "expected a full path, or one that starts with ~/")
            return fallback
        }
        return s
    }

    func optionalString(_ key: String) -> String? {
        guard let v = take(key) else { return nil }
        guard let s = v.string else { report(key, "expected text in quotes"); return nil }
        return s.isEmpty ? nil : s
    }

    func strings(_ key: String, _ fallback: [String]) -> [String] {
        guard let v = take(key) else { return fallback }
        guard let a = v.array else { report(key, "expected a list"); return fallback }
        let out = a.compactMap(\.string)
        if out.count != a.count { report(key, "expected a list of text in quotes") }
        return out
    }

    func number(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double {
        guard let v = take(key) else { return fallback }
        guard let n = v.number else { report(key, "expected a number"); return fallback }
        if !range.contains(n) { report(key, "\(text(n)) is outside \(text(range.lowerBound)) to \(text(range.upperBound))") }
        return clamp(n, range.lowerBound, range.upperBound)
    }

    func optionalNumber(_ key: String, _ range: ClosedRange<Double>) -> Double? {
        // Settings empties a field with "", as it does the other texts.
        if table[key]?.string == "" { _ = take(key); return nil }
        // What is no number is reported there and counts as not set, not as the lowest number allowed.
        guard table[key]?.number != nil else { _ = number(key, 0, range); return nil }
        return number(key, range.lowerBound, range)
    }

    func int(_ key: String, _ fallback: Int, _ range: ClosedRange<Int>) -> Int {
        guard let v = take(key) else { return fallback }
        guard case .int(let i) = v else { report(key, "expected a whole number"); return fallback }
        let n = Int(clamping: i)
        if !range.contains(n) { report(key, "\(n) is outside \(range.lowerBound) to \(range.upperBound)") }
        return clamp(n, range.lowerBound, range.upperBound)
    }

    func choice<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
        guard let v = take(key) else { return fallback }
        guard let s = v.string, let c = T(rawValue: s.lowercased()) else {
            report(key, "unknown choice")
            return fallback
        }
        return c
    }

    func colour(_ key: String, _ fallback: RGBA) -> RGBA {
        guard let v = take(key) else { return fallback }
        guard let s = v.string, let c = RGBA(hex: s) else {
            report(key, "expected a colour such as \"#RRGGBB\" or \"#RRGGBBAA\"")
            return fallback
        }
        return c
    }

    func tables(_ key: String) -> [[String: TOMLValue]] {
        guard let v = take(key) else { return [] }
        guard let a = v.array else { report(key, "expected [[\(name(key))]] entries"); return [] }
        return a.compactMap(\.table)
    }

    func table(_ key: String, _ body: (Reader) -> Void) {
        guard let v = take(key) else { return }
        guard let t = v.table else { report(key, "expected a [\(name(key))] table"); return }
        let r = Reader(t, name(key), problems)
        body(r)
        r.finish()
    }

    func finish() {
        for key in table.keys.sorted() where !used.contains(key) { report(key, "unknown key") }
    }

    private func text(_ d: Double) -> String { ConfigEdit.literal(d) }
}
