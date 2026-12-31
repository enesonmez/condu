// What the Settings window shows: pages of boxes with rows, each bound to one
// key of config.toml. Pure data; the window (ConduKit) only draws it. What a
// tab can be set to is on a page of its own, reached through "Tabs".

import Foundation

public enum SettingValue: Equatable {
    case bool(Bool)
    case string(String)
    case number(Double)

    /// As it is written in config.toml.
    public var literal: String {
        switch self {
        case .bool(let b): return ConfigEdit.literal(b)
        case .string(let s): return ConfigEdit.literal(s)
        case .number(let n): return ConfigEdit.literal(n)
        }
    }
}

public struct SettingChoice: Equatable {
    public let value: String
    public let label: String
    public init(_ value: String, _ label: String) {
        self.value = value
        self.label = label
    }
}

public enum SettingControl: Equatable {
    case toggle
    case choice([SettingChoice])
    /// The sets of colours, each shown as it looks.
    case colours([SettingChoice])
    /// One of the screens the Mac has now, or the main one.
    case screen
    case slider(min: Double, max: Double, step: Double, unit: String)
    case text(placeholder: String)
    /// A folder, picked in macOS' own window; `usual` names the one that is used while none was picked.
    case folder(usual: String)
    /// Something to do rather than to set; the row's key names it.
    case button(title: String)
    /// A combination of keys, set by pressing it.
    case keys
    /// Keys that are what they are: shown, not set.
    case fixedKeys([String])
    /// Words only.
    case info
}

public struct SettingRow: Equatable {
    public let table: String
    public let key: String
    /// English; shown through `tr`.
    public let label: String
    public let detail: String
    public let control: SettingControl
    /// The permission of macOS it needs, or that adds something to it: said below it.
    public let needs: Need?

    public var id: String { table.isEmpty ? key : "\(table).\(key)" }

    public init(_ table: String, _ key: String, _ label: String, _ detail: String = "", _ control: SettingControl, needs: Need? = nil) {
        self.table = table
        self.key = key
        self.label = label
        self.detail = detail
        self.control = control
        self.needs = needs
    }
}

/// Rows that belong together, in a box of their own.
public struct SettingsBox: Equatable {
    /// English; shown through `tr`. Empty where the page's own title says it all.
    public let title: String
    public let rows: [SettingRow]
    /// Only its title shows until the user opens it, and it has a button that puts its rows back to what they came with.
    public let folds: Bool

    init(_ title: String, _ rows: [SettingRow], folds: Bool = false) {
        self.title = title
        self.rows = rows
        self.folds = folds
    }
}

public struct SettingsPage: Equatable {
    public let id: String
    public let title: String
    public let symbol: String
    public let boxes: [SettingsBox]
    /// The page is a tab's own: it is found under "Tabs", in the island's row of signs.
    public let tab: PanelID?

    init(id: String, title: String, symbol: String, _ boxes: [SettingsBox]) {
        (self.id, self.title, self.symbol, self.boxes, tab) = (id, title, symbol, boxes, nil)
    }

    init(_ tab: PanelID, _ boxes: [SettingsBox]) {
        (id, title, symbol, self.boxes, self.tab) = (tab.rawValue, tab.title, tab.symbols[0], boxes, tab)
    }

    /// Whether the island shows the tab; nil on a page that is no tab's.
    public var shown: SettingRow? { tab.map { SettingRow(SettingsModel.tabsTable, $0.rawValue, $0.title, "", .toggle) } }

    public var rows: [SettingRow] { (shown.map { [$0] } ?? []) + boxes.flatMap(\.rows) }
}

public enum SettingsModel {
    /// Tables that are not in config.toml: their rows are handled by the app.
    public static let tabsTable = "tabs"
    /// The page that shows the tabs' own pages.
    public static let tabsPage = "tabs"
    public static let actionTable = "action"
    /// Its rows are the names in `[ai] show`.
    public static let aiTable = "assistant"
    /// Its rows are the names in `[notifications] mute`.
    public static let mutedTable = "muted"
    /// Nor are these: each is one of macOS' permissions.
    public static let permissionTable = "permission"

    /// `config` only adds rows for what the user has named in it.
    public static func pages(_ config: Config = Config()) -> [SettingsPage] {
        let languages = [SettingChoice("system", "Same as the Mac")] + Lang.allCases.map { SettingChoice($0.rawValue, $0.nativeName) }
        let themes = Theme.builtins().map {
            SettingChoice($0.name, $0.name.prefix(1).uppercased() + $0.name.dropFirst())
        }
        return [
            SettingsPage(id: "general", title: "General", symbol: "gearshape", [
                SettingsBox("Condu", [
                    SettingRow("general", "language", "Language", "", .choice(languages)),
                    SettingRow("general", "start_at_login", "Start when I log in", "", .toggle),
                    SettingRow("general", "show_menu_icon", "Show the menu bar icon",
                               "Without it, open Condu again from Applications to get to Settings.", .toggle),
                ]),
                SettingsBox("With several screens", [
                    SettingRow("general", "follow", "Which screen", "", .choice([
                        SettingChoice("follow", "Where the pointer is"), SettingChoice("primary", "The main screen"),
                        SettingChoice("fixed", "The one picked below"),
                    ])),
                    SettingRow("general", "fixed_screen", "Picked screen", "While it isn't connected, the main one.", .screen),
                ]),
                SettingsBox("Updates", [
                    // (Its label is Condu's version. What it says and what its button does follow the updater: `AppServices.updateWords`.)
                    SettingRow(actionTable, "update", "Updates", "", .button(title: "Look now")),
                    SettingRow("general", "updates", "Look for updates", "Once a day. A new one is installed only when you say so.", .toggle),
                ]),
            ]),
            SettingsPage(id: "island", title: "Island", symbol: "macwindow", [
                SettingsBox("The island's colours", [
                    SettingRow("", "theme", "The island's colours", "", .colours(themes)),
                    SettingRow("general", "system_accent", "Use the Mac's accent colour", "", .toggle),
                    SettingRow("island", "opacity", "Opacity", "How much of what is behind shows through.",
                               .slider(min: Theme.opacityMin, max: 100, step: 5, unit: "%")),
                ]),
                SettingsBox("While the island is closed", [
                    SettingRow("island", "idle", "When nothing is going on",
                               "Automatic is the clock, or the thin line while macOS doesn't let Condu see the menu bar's icons.", .choice([
                        SettingChoice("auto", "Automatic"), SettingChoice("clock", "Clock"), SettingChoice("line", "Thin line"),
                        SettingChoice("pill", "Empty pill"), SettingChoice("hidden", "Hidden"),
                    ])),
                    SettingRow("island", "shape", "Shape", "", .choice([
                        SettingChoice("auto", "Automatic"), SettingChoice("hanging", "Hanging from the edge"),
                        SettingChoice("floating", "Floating"),
                    ])),
                    SettingRow("island", "hide_in_fullscreen", "Hide for fullscreen apps", "", .toggle),
                ]),
                SettingsBox("When the pointer comes", [
                    SettingRow("island", "hover_delay_ms", "Opens after", "How long the pointer has to rest on it.",
                               .slider(min: 0, max: 5000, step: 50, unit: "ms")),
                    SettingRow("island", "collapse_delay_ms", "Closes after", "", .slider(min: 0, max: 5000, step: 50, unit: "ms")),
                ]),
                SettingsBox("Fine tuning", [
                    SettingRow("island", "expanded_w", "Open width", "", .slider(min: Placement.openWidthMin, max: 1200, step: 10, unit: "pt")),
                    SettingRow("island", "expanded_h", "Open height", "", .slider(min: 200, max: 600, step: 10, unit: "pt")),
                    SettingRow("island", "radius_expanded", "Open corners", "", .slider(min: 0, max: 60, step: 1, unit: "pt")),
                    SettingRow("island", "collapsed_w", "Closed width", "", .slider(min: 110, max: 600, step: 10, unit: "pt")),
                    SettingRow("island", "collapsed_h", "Closed height", "Hanging from the edge, it is as tall as the menu bar.",
                               .slider(min: 20, max: 80, step: 1, unit: "pt")),
                    SettingRow("island", "radius_collapsed", "Closed corners", "", .slider(min: 0, max: 60, step: 1, unit: "pt")),
                    SettingRow("island", "top_offset", "Gap from top", "", .slider(min: 0, max: 200, step: 2, unit: "pt")),
                    SettingRow("island", "slim_w", "Thin line width", "", .slider(min: 20, max: 600, step: 10, unit: "pt")),
                    SettingRow("island", "slim_h", "Thin line thickness", "",
                               .slider(min: Placement.slimHMin, max: Placement.slimHMax, step: 1, unit: "pt")),
                ], folds: true),
            ]),
            // (What stands on it are the pages of the tabs, below.)
            SettingsPage(id: tabsPage, title: "Tabs", symbol: "square.grid.2x2", []),
            SettingsPage(id: "popups", title: "Popups", symbol: "bubble.left", [
                SettingsBox("Sound and keyboard", [
                    SettingRow("popups", "volume", "Volume", "", .toggle),
                    SettingRow("popups", "take_volume_keys", "Show it instead of the Mac's own volume popup",
                               "Condu then answers the volume keys itself.", .toggle, needs: .accessibility),
                    SettingRow("popups", "mic", "Microphone", "", .toggle),
                    SettingRow("popups", "caps_lock", "Caps Lock", "", .toggle, needs: .accessibility),
                ]),
                SettingsBox("Connections and charging", [
                    SettingRow("popups", "bluetooth", "A Bluetooth device connects", "", .toggle, needs: .bluetooth),
                    SettingRow("popups", "bluetooth_gone", "A Bluetooth device goes away", "", .toggle),
                    SettingRow("popups", "wifi", "A Wi-Fi network is joined or left", "", .toggle, needs: .location),
                    SettingRow("popups", "power", "The charger is plugged in or pulled", "", .toggle),
                ]),
                SettingsBox("For all of them", [
                    SettingRow("popups", "duration_ms", "Stay for", "Those with two lines stay three times as long.",
                               .slider(min: 300, max: 10000, step: 100, unit: "ms")),
                ]),
            ]),
            SettingsPage(id: "keys", title: "Keys and help", symbol: "keyboard", [
                SettingsBox("In every app", [
                    SettingRow("search", "hotkey", "Search", "Pressed again, it closes.", .keys),
                    SettingRow("screenshots", "hotkey", "Screenshot", "", .keys, needs: .screenRecording),
                    SettingRow(actionTable, "key-volume", "Volume keys", "Whether Condu answers them is set under Popups. With ⇧⌥ they go a quarter of a step.", .info),
                ]),
                SettingsBox("While the island is open", [
                    SettingRow(actionTable, "key-close", "Closes the island", "", .fixedKeys(["Esc"])),
                    SettingRow(actionTable, "key-results", "Goes through the results", "Search", .fixedKeys(["↑", "↓"])),
                    SettingRow(actionTable, "key-open", "Opens the result, copies the answer of a sum", "Search", .fixedKeys(["↩"])),
                    SettingRow(actionTable, "key-reveal", "Shows the file in Finder", "Search", .fixedKeys(["⌘", "↩"])),
                    SettingRow(actionTable, "key-add", "Adds what you wrote", "Todo, Calendar", .fixedKeys(["↩"])),
                    SettingRow(actionTable, "key-days", "Goes from day to day and week to week", "Calendar", .fixedKeys(["←", "→", "↑", "↓"])),
                ]),
                SettingsBox("Help", [
                    SettingRow(actionTable, "guide", "The guide", "Every tab and every setting. On GitHub, in English.", .button(title: "Open")),
                ]),
            ]),
            SettingsPage(id: "permissions", title: "Permissions", symbol: "lock.shield", [
                SettingsBox("", need(.accessibility, .fullDisk, .screenRecording, .location, .bluetooth)),
                SettingsBox("", need(.music, .spotify, .systemEvents)),
            ]),
            SettingsPage(id: "about", title: "About Condu", symbol: "info.circle", [
                SettingsBox("", News.rows),
                SettingsBox("Data and settings", [
                    SettingRow(actionTable, "open-data", "Your data", "Settings, notes, history: all of it is in one folder.",
                               .button(title: "Show in Finder")),
                    SettingRow(actionTable, "open-config", "config.toml", "Every setting, as text.", .button(title: "Open")),
                    SettingRow(actionTable, "defaults", "Back to the default settings", "Your notes and your other data stay.", .button(title: "Put back…")),
                ]),
            ]),
        ] + PanelID.standard.map { SettingsPage($0, boxes(of: $0, config)) }
    }

    private static func need(_ all: Need...) -> [SettingRow] {
        all.map { SettingRow(permissionTable, $0.rawValue, $0.title, $0.purpose, .info, needs: $0) }
    }

    /// The settings of a tab.
    private static func boxes(of tab: PanelID, _ config: Config) -> [SettingsBox] {
        switch tab {
        case .music: return [
            SettingsBox("", [
                SettingRow("music", "player", "Player", "", .choice([
                    SettingChoice("auto", "Whichever plays"), SettingChoice("music", "Music"), SettingChoice("spotify", "Spotify"),
                ])),
                SettingRow("music", "lyrics", "Synced lyrics", "Asks LRCLIB with the song's title and artist.", .toggle),
            ]),
            SettingsBox("While the island is closed", [
                SettingRow("island", "music_title", "Show the song's title on the closed island", "", .toggle),
                SettingRow("island", "music_line", "Stay a thin line while music plays", "", .toggle),
            ]),
        ]
        case .ai: return [SettingsBox("Which assistants the AI tab shows", AILinks.all.map { SettingRow(aiTable, $0.id, $0.name, "", .toggle) })]
        case .calendar: return [
            SettingsBox("", [
                SettingRow(actionTable, "calendars", "Your calendars", "Google Calendar, Outlook or Todoist, by their secret link.",
                           .button(title: "Manage…")),
                SettingRow("calendar", "first_weekday", "Week starts on", "", .choice([
                    SettingChoice("0", "As the region says"), SettingChoice("2", "Monday"), SettingChoice("3", "Tuesday"),
                    SettingChoice("4", "Wednesday"), SettingChoice("5", "Thursday"), SettingChoice("6", "Friday"),
                    SettingChoice("7", "Saturday"), SettingChoice("1", "Sunday"),
                ])),
            ]),
            SettingsBox("", [
                SettingRow("calendar", "event_reminders", "Say so ten minutes before an event", "", .toggle),
                SettingRow("calendar", "event_5_min", "Say so five minutes before an event", "", .toggle),
                SettingRow("calendar", "event_start", "Say so when an event starts", "", .toggle),
                SettingRow("calendar", "sound", "Play a sound with these and with reminders", "", .toggle),
            ]),
        ]
        case .clipboard: return [
            SettingsBox("", [
                SettingRow("clipboard", "enabled", "Keep what I copy", "", .toggle),
                SettingRow("clipboard", "max_items", "Keep at most", "", .slider(min: 10, max: 2000, step: 10, unit: "")),
                SettingRow("clipboard", "max_images_mb", "Room for pictures", "At 0 no picture is kept.",
                           .slider(min: 0, max: 2000, step: 50, unit: "MB")),
            ]),
            SettingsBox("", [
                SettingRow("clipboard", "keep_private", "Keep copies from password managers too",
                           "They are encrypted for your account. Off: they are left out.", .toggle),
            ]),
        ]
        case .search: return [SettingsBox("", [
            SettingRow("search", "hotkey", "Key", "It opens Search in every app.", .keys),
            SettingRow("search", "files", "Find files too", "", .toggle),
            SettingRow("search", "apps", "Show a row of my apps", "The ones you pick, while nothing is typed.", .toggle),
        ])]
        case .tools: return [SettingsBox("", [
            SettingRow("screenshots", "hotkey", "Screenshot key", "", .keys, needs: .screenRecording),
            SettingRow("screenshots", "folder", "Screenshots folder", "", .folder(usual: "Pictures/Screenshots")),
            SettingRow("screenshots", "copy", "Copy each screenshot", "", .toggle),
            SettingRow("screenshots", "sound", "Play the camera sound", "", .toggle),
        ])]
        case .widgets: return [SettingsBox("Weather", [
            SettingRow("widgets", "place", "Place for the weather", "Only this goes to Open-Meteo.", .text(placeholder: "Istanbul")),
            SettingRow("widgets", "latitude", "Latitude", "With both numbers, they go to Open-Meteo instead of the name.",
                       .text(placeholder: "38.72")),
            SettingRow("widgets", "longitude", "Longitude", "", .text(placeholder: "-9.14")),
            SettingRow("widgets", "unit", "Temperature", "", .choice([
                SettingChoice("auto", "As the region says"), SettingChoice("celsius", "°C"), SettingChoice("fahrenheit", "°F"),
            ])),
        ])]
        case .wallpapers: return [SettingsBox("", [
            SettingRow("wallpapers", "daily", "A new wallpaper every day", "If yours is one that moves, Condu can't bring it back.", .toggle),
        ])]
        case .notifications:
            let muted = config.notifications.mute.reduce([]) { Notices.muted($0, with: $1) }
            return [
                SettingsBox("", [
                    SettingRow("notifications", "system", "Show the Mac's notifications",
                               "Reads what Notification Centre holds.", .toggle, needs: .fullDisk),
                    SettingRow("popups", "notifications", "Show a new one on the closed island", "", .toggle),
                ]),
                SettingsBox("Muted apps", muted.isEmpty
                    ? [SettingRow(actionTable, "muted", "None", "The bell beside an app in the Notifications tab mutes it.", .info)]
                    : muted.map { SettingRow(mutedTable, $0, $0, "", .button(title: "Unmute this app")) }),
            ]
        case .todo, .notes, .shelf, .taskmgr, .screentime, .controls:
            return [SettingsBox("", [SettingRow(actionTable, "none-\(tab.rawValue)", "This tab has no other settings.", "", .info)])]
        }
    }

    /// Rows that do nothing just now, and so are not shown. `notched`: every screen the Mac has now has a notch.
    public static func idle(_ config: Config, notched: Bool) -> Set<String> {
        var out: Set<String> = config.general.follow == .fixed ? [] : ["general.fixed_screen"]
        if Placement.hangs(config.island) {
            out.insert("island.top_offset")
            if notched { out.formUnion(["island.collapsed_w", "island.collapsed_h", "island.slim_w", "island.slim_h"]) }
        }
        return out
    }

    public static func row(_ id: String, _ config: Config = Config()) -> SettingRow? {
        for page in pages(config) { if let r = page.rows.first(where: { $0.id == id }) { return r } }
        return nil
    }

    /// What is said below a row about the permission it needs; nil when it needs none.
    public static func line(_ row: SettingRow, _ value: SettingValue?, _ permission: (Need) -> Permission) -> NeedLine? {
        guard let need = row.needs else { return nil }
        if row.table == permissionTable { return .listed(need, permission(need)) }
        switch value {
        case .bool(let on)?: return .below(need, permission(need), on: on)
        case .string(let s)?: return .below(need, permission(need), on: !s.isEmpty)
        default: return .below(need, permission(need), on: true)
        }
    }

    /// Every setting's value, by row id, as the config has it now.
    public static func values(_ c: Config) -> [String: SettingValue] {
        var v: [String: SettingValue] = [
            "theme": .string(c.theme),
            "general.language": .string(c.general.language),
            "general.start_at_login": .bool(c.general.startAtLogin),
            "general.show_menu_icon": .bool(c.general.showMenuIcon),
            "general.updates": .bool(c.general.updates),
            "general.follow": .string(c.general.follow.rawValue),
            "general.fixed_screen": .string(c.general.fixedScreen ?? ""),
            "general.system_accent": .bool(c.general.systemAccent),
            "island.opacity": .number(c.island.opacity ?? c.resolvedTheme().opacity),
            "island.shape": .string(c.island.shape.rawValue),
            "island.idle": .string(c.island.idle.rawValue),
            "island.hide_in_fullscreen": .bool(c.island.hideInFullscreen),
            "island.music_title": .bool(c.island.musicTitle),
            "island.music_line": .bool(c.island.musicLine),
            "island.expanded_w": .number(c.island.expandedW),
            "island.expanded_h": .number(c.island.expandedH),
            "island.radius_expanded": .number(c.island.radiusExpanded),
            "island.collapsed_w": .number(c.island.collapsedW),
            "island.collapsed_h": .number(c.island.collapsedH),
            "island.radius_collapsed": .number(c.island.radiusCollapsed),
            "island.top_offset": .number(c.island.topOffset),
            "island.slim_w": .number(c.island.slimW),
            "island.slim_h": .number(c.island.slimH),
            "island.hover_delay_ms": .number(Double(c.island.hoverDelayMs)),
            "island.collapse_delay_ms": .number(Double(c.island.collapseDelayMs)),
            "popups.volume": .bool(c.popups.volume),
            "popups.take_volume_keys": .bool(c.popups.takeVolumeKeys),
            "popups.mic": .bool(c.popups.mic),
            "popups.caps_lock": .bool(c.popups.capsLock),
            "popups.bluetooth": .bool(c.popups.bluetooth),
            "popups.bluetooth_gone": .bool(c.popups.bluetoothGone),
            "popups.wifi": .bool(c.popups.wifi),
            "popups.power": .bool(c.popups.power),
            "popups.notifications": .bool(c.popups.notifications),
            "popups.duration_ms": .number(Double(c.popups.durationMs)),
            "music.player": .string(c.music.player),
            "music.lyrics": .bool(c.music.lyrics),
            "calendar.event_reminders": .bool(c.calendar.eventReminders),
            "calendar.event_5_min": .bool(c.calendar.eventFive),
            "calendar.event_start": .bool(c.calendar.eventStart),
            "calendar.sound": .bool(c.calendar.sound),
            "calendar.first_weekday": .string(String(c.calendar.firstWeekday)),
            "clipboard.enabled": .bool(c.clipboard.enabled),
            "clipboard.max_items": .number(Double(c.clipboard.maxItems)),
            "clipboard.max_images_mb": .number(Double(c.clipboard.maxImagesMB)),
            "clipboard.keep_private": .bool(c.clipboard.keepPrivate),
            "search.hotkey": .string(c.search.hotkey),
            "search.files": .bool(c.search.files),
            "search.apps": .bool(c.search.apps),
            "screenshots.hotkey": .string(c.screenshots.hotkey),
            "screenshots.folder": .string(c.screenshots.folder),
            "screenshots.copy": .bool(c.screenshots.copy),
            "screenshots.sound": .bool(c.screenshots.sound),
            "widgets.place": .string(c.widgets.place),
            "widgets.latitude": .string(c.widgets.latitude.map { ConfigEdit.literal($0) } ?? ""),
            "widgets.longitude": .string(c.widgets.longitude.map { ConfigEdit.literal($0) } ?? ""),
            "widgets.unit": .string(c.widgets.unit.rawValue),
            "wallpapers.daily": .bool(c.wallpapers.daily),
            "notifications.system": .bool(c.notifications.system),
        ]
        let shown = c.panelOrder
        for id in PanelID.allCases { v["\(tabsTable).\(id.rawValue)"] = .bool(shown.contains(id)) }
        for a in AILinks.all { v["\(aiTable).\(a.id)"] = .bool(c.ai.show.isEmpty || c.ai.show.contains(a.id)) }
        for app in c.notifications.mute { v["\(mutedTable).\(app)"] = .bool(true) }
        return v
    }

    /// What to write for `row` set to `value`: the table, the key and the TOML.
    /// Nil for rows that are not a key of config.toml.
    public static func edit(_ row: SettingRow, _ value: SettingValue, config: Config) -> (table: String, key: String, literal: String)? {
        if row.table == actionTable { return nil }
        if row.table == tabsTable {
            guard case .bool(let on) = value, let id = PanelID(rawValue: row.key) else { return nil }
            var list = config.panels
            if on { if !list.contains(id.rawValue) { list = PanelID.with(list, adding: id) } } else {
                list.removeAll { $0 == id.rawValue }
            }
            return ("", "panels", ConfigEdit.literal(list))
        }
        if row.table == aiTable {
            guard case .bool(let on) = value else { return nil }
            let shown = AILinks.all.map(\.id).filter { $0 == row.key ? on : config.ai.show.isEmpty || config.ai.show.contains($0) }
            // An empty list stands for all of them, so none needs a word that is no assistant.
            return ("ai", "show", ConfigEdit.literal(shown.isEmpty ? ["none"] : shown.count == AILinks.all.count ? [] : shown))
        }
        if row.table == mutedTable {
            guard case .bool(let on) = value else { return nil }
            let others = config.notifications.mute.filter { !Notices.isMuted($0, [row.key]) }
            return ("notifications", "mute", ConfigEdit.literal(on ? others + [row.key] : others))
        }
        // The week's first day is a number in the file and a choice in the window.
        if row.id == "calendar.first_weekday", case .string(let s) = value { return (row.table, row.key, String(Int(s) ?? 0)) }
        // A number or nothing is a field in the window. What is no number stays text, which the config refuses.
        if ["widgets.latitude", "widgets.longitude"].contains(row.id), case .string(let s) = value,
           let n = Double(s.replacingOccurrences(of: ",", with: ".")) { return (row.table, row.key, ConfigEdit.literal(n)) }
        if case .slider = row.control, case .number(let n) = value { return (row.table, row.key, ConfigEdit.literal(n.rounded())) }
        return (row.table, row.key, value.literal)
    }
}
