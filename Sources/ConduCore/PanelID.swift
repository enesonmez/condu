// The tabs of the open island: their names in config.toml, their titles and
// their pictures, and the order the user keeps them in.

import Foundation

public enum PanelID: String, CaseIterable, Codable {
    case music, search, ai, calendar, todo, notes, widgets, wallpapers, tools, shelf, taskmgr, screentime, clipboard,
         notifications, controls

    /// The tab's name, in English: translate it with `tr` where it is shown.
    public var title: String {
        switch self {
        case .music: return "Music"
        case .search: return "Search"
        case .ai: return "AI"
        case .calendar: return "Calendar"
        case .todo: return "Todo"
        case .notes: return "Notes"
        case .widgets: return "Widgets"
        case .wallpapers: return "Wallpapers"
        case .tools: return "Tools"
        case .shelf: return "File shelf"
        case .taskmgr: return "Task Manager"
        case .screentime: return "Screen time"
        case .clipboard: return "Clipboard"
        case .notifications: return "Notifications"
        case .controls: return "Quick Controls"
        }
    }

    /// SF Symbols for the tab, the first one this macOS has (some came after macOS 11).
    public var symbols: [String] {
        switch self {
        case .music: return ["music.note"]
        case .search: return ["magnifyingglass"]
        case .ai: return ["sparkles"]
        case .calendar: return ["calendar"]
        case .todo: return ["checkmark.circle"]
        case .notes: return ["square.and.pencil"]
        case .widgets: return ["square.grid.2x2"]
        case .wallpapers: return ["photo"]
        case .tools: return ["wrench.and.screwdriver", "wrench"]
        case .shelf: return ["tray.full", "tray"]
        case .taskmgr: return ["waveform.path.ecg"]
        case .screentime: return ["hourglass"]
        case .clipboard: return ["doc.on.clipboard"]
        case .notifications: return ["bell"]
        case .controls: return ["slider.horizontal.3"]
        }
    }

    /// Every tab, in the order a new config has them.
    public static let standard: [PanelID] = allCases

    /// Which tabs there were when `panels` was written.
    public static let listVersion = 1

    /// Tabs in config order; unknown names and duplicates are dropped.
    public static func order(_ names: [String]) -> [PanelID] {
        var out: [PanelID] = []
        for name in names {
            if let id = PanelID(rawValue: name.lowercased()), !out.contains(id) { out.append(id) }
        }
        return out
    }

    /// `names` with the tabs in `shown` put in that order; the others
    /// (unknown ones, tabs this Mac can't offer) stay where they are.
    public static func reordered(_ names: [String], shown: [PanelID]) -> [String] {
        var next = shown.map(\.rawValue).makeIterator()
        var out: [String] = []
        for name in names {
            if let id = PanelID(rawValue: name.lowercased()), shown.contains(id) {
                if let n = next.next() { out.append(n) }
            } else {
                out.append(name)
            }
        }
        while let n = next.next() { out.append(n) }
        return out
    }

    /// `list` with `name` after the tab it usually comes after (or the next one before that which is there).
    public static func with(_ list: [String], adding name: PanelID) -> [String] {
        var out = list.filter { $0 != name.rawValue }
        let before = standard.firstIndex(of: name) ?? standard.count
        var at = 0
        for candidate in standard[..<before].reversed() {
            if let i = out.firstIndex(of: candidate.rawValue) { at = i + 1; break }
        }
        out.insert(name.rawValue, at: at)
        return out
    }
}
