// Quick search (pure): what a result is, how well a name answers what was
// typed, and the list of the last things opened. Everything is looked up on
// this Mac; only "Search the web" goes out, and only when it is picked.

import Foundation

public struct SearchResult: Equatable, Codable {
    public enum Kind: String, Codable {
        case app, page, file, folder, web, answer
    }

    public var kind: Kind
    /// A settings page's name is in English and shown through `tr`.
    public var name: String
    /// A file's folder; empty for the rest.
    public var detail: String
    /// An app's or file's path, a page's address, the words for the web, or the answer to copy.
    public var target: String

    public init(kind: Kind, name: String, detail: String = "", target: String) {
        self.kind = kind
        self.name = name
        self.detail = detail
        self.target = target
    }

    public var shownName: String { kind == .page ? tr(name) : name }

    public var shownDetail: String {
        switch kind {
        case .app: return tr("App")
        case .page: return tr("Settings")
        case .file, .folder: return detail
        case .web: return tr("Search the web")
        case .answer: return tr("Return copies it")
        }
    }
}

public extension String {
    /// As what is typed is compared with a name: without case and accents, and with a dotless "ı" as "i",
    /// so "iş" finds "İş Bankası" and "muzik" "Müzik". What is typed is folded once, not for every name.
    /// (By `NSString`: with a history of long copies Swift's own search took a tenth of a second for every letter typed.)
    var folded: String {
        let plain = folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) as NSString
        return plain.replacingOccurrences(of: "ı", with: "i", options: .literal, range: NSRange(location: 0, length: plain.length))
    }

    /// Whether `other` is in it, both `folded`.
    func holds(_ other: String) -> Bool { (self as NSString).range(of: other).location != NSNotFound }
}

public enum SearchRank {
    /// Most results shown.
    public static let most = 14
    /// Where a settings page and a file stand against an app that matches as well.
    static let pageAfter = 2
    static let fileAfter = 4
    /// Files of one name shown at most.
    static let sameName = 2

    /// The ways Spotlight is asked for a typed word: as it is, without its accents, and that with a dotless i. On a
    /// Mac set to Turkish it takes "I" for "ı" alone, so "isparta" would not find "Isparta".
    /// shortcut: "muzik" doesn't find the file "Müzik" there, ask for more spellings if somebody misses it.
    public static func spellings(_ word: String) -> [String] {
        let plain = word.folded
        return [word, plain, plain.replacingOccurrences(of: "i", with: "ı")].reduce(into: []) {
            if !$0.contains($1) { $0.append($1) }
        }
    }

    /// How well `name` answers `query` (already `folded`), lower being better; nil: not at all.
    static func score(_ name: String, _ query: String) -> Int? {
        if query.isEmpty { return nil }
        let name = name.folded
        if name == query { return 0 }
        if name.hasPrefix(query) { return 10 }
        let words = name.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
        let asked = query.split(whereSeparator: \.isWhitespace).map(String.init)
        if asked.allSatisfy({ q in words.contains { $0.hasPrefix(q) } }) { return 20 }
        let initials = String(words.compactMap(\.first))
        if query.count > 1, initials.hasPrefix(query) { return 30 }
        // One or two letters inside a word match nearly everything.
        if query.count > 2, asked.allSatisfy({ name.contains($0) }) { return 50 }
        return nil
    }

    /// A folder with its middle left out: "~/…/Reports/2026".
    public static func shortFolder(_ dir: String, home: String) -> String {
        var d = dir
        if !home.isEmpty, d == home || d.hasPrefix(home + "/") { d = "~" + d.dropFirst(home.count) }
        let parts = d.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count > 4 else { return d }
        return "\(parts[0])/\(parts[1])/…/\(parts[parts.count - 2])/\(parts[parts.count - 1])"
    }

    /// The results for `query`, best first: apps, settings pages, then files
    /// (paths as the Mac's index gave them, newest first), and the web last.
    public static func results(query: String, apps: [SearchResult], pages: [(result: SearchResult, words: [String])],
                               files: [String], home: String, isFolder: (String) -> Bool = { _ in false }) -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        let typed = q.folded
        var out: [SearchResult] = []
        if let v = Calc.eval(q) { out.append(SearchResult(kind: .answer, name: Calc.shown(v), target: Calc.shown(v))) }

        var scored: [(Int, Int, SearchResult)] = []
        var order = 0
        for app in apps {
            // An app is found by its name in the user's language and by the name of its file ("Calculator").
            let file = ((app.target as NSString).lastPathComponent as NSString).deletingPathExtension
            if let s = [score(app.name, typed), score(file, typed)].compactMap({ $0 }).min() {
                scored.append((s, order, app))
                order += 1
            }
        }
        for page in pages {
            // A page is also found by what people call it, and by its name in the user's language.
            let names = [page.result.name, tr(page.result.name)] + page.words
            if let s = names.compactMap({ score($0, typed) }).min() {
                scored.append((s + pageAfter, order, page.result))
                order += 1
            }
        }
        var sameName: [String: Int] = [:]
        for path in files {
            let name = (path as NSString).lastPathComponent
            // "notes" is "Notes.pdf" by name as much as it is the app Notes.
            let bare = (name as NSString).deletingPathExtension
            guard let s = [score(name, typed), score(bare, typed)].compactMap({ $0 }).min() else { continue }
            let key = name.lowercased()
            sameName[key, default: 0] += 1
            if sameName[key, default: 0] > SearchRank.sameName { continue }
            let dir = (path as NSString).deletingLastPathComponent
            scored.append((s + fileAfter, order, SearchResult(kind: isFolder(path) ? .folder : .file, name: name,
                                                              detail: shortFolder(dir, home: home), target: path)))
            order += 1
        }
        scored.sort { ($0.0, $0.1) < ($1.0, $1.1) }
        out += scored.prefix(most - out.count - 1).map(\.2)
        out.append(SearchResult(kind: .web, name: trf("Search the web for “{}”", q), target: q))
        return out
    }

    /// The address a web search for `words` opens.
    public static func webURL(_ words: String) -> URL? {
        var c = URLComponents(string: "https://www.google.com/search")
        c?.queryItems = [URLQueryItem(name: "q", value: words)]
        return c?.url
    }
}

/// What was opened from Search, the last first: shown while nothing is typed.
public enum SearchRecents {
    public static let most = 10

    /// `list` with `item` as its first; answers and web searches are not kept.
    public static func adding(_ item: SearchResult, to list: [SearchResult]) -> [SearchResult] {
        guard item.kind != .answer, item.kind != .web else { return list }
        var out = list.filter { !($0.kind == item.kind && $0.target == item.target) }
        out.insert(item, at: 0)
        return Array(out.prefix(most))
    }

    /// Without what is no longer there (a file moved, an app removed). What sits on a disk that is only
    /// unplugged stays: it comes back with the disk.
    public static func existing(_ list: [SearchResult], exists: (String) -> Bool) -> [SearchResult] {
        list.filter { $0.kind == .page || exists($0.target) || Shelf.isAway($0.target, exists: exists) }
    }
}

/// The row of apps the user picked, shown in Search while nothing is typed.
/// It is Search's own shortcut: nothing is read from the Dock or changed in it.
public enum AppRow {
    /// Most apps in the row (beside them there is the button to pick them).
    public static let most = 7

    /// `list` with `app` at its end, or without it if it was there; nil when
    /// there is no room. Apps that are gone give up their place before a new one is refused.
    public static func toggling(_ app: SearchResult, in list: [SearchResult], exists: (String) -> Bool) -> [SearchResult]? {
        if list.contains(where: { $0.target == app.target }) { return list.filter { $0.target != app.target } }
        guard app.kind == .app else { return nil }
        let kept = list.count < most ? list : list.filter { exists($0.target) }
        return kept.count < most ? kept + [app] : nil
    }

    /// The app at `target` put where the one at `to` is among the `shown`
    /// ones; those not shown (gone for now) keep their place behind them.
    public static func moving(_ target: String, to: Int, in list: [SearchResult], shown: [SearchResult]) -> [SearchResult] {
        guard let from = shown.firstIndex(where: { $0.target == target }) else { return list }
        var order = shown
        let app = order.remove(at: from)
        order.insert(app, at: min(max(to, 0), order.count))
        return order + list.filter { a in !shown.contains { $0.target == a.target } }
    }

    /// The names as macOS gives them now: the Mac's language may have changed since an app was picked.
    public static func renamed(_ list: [SearchResult], from apps: [SearchResult]) -> [SearchResult] {
        list.map { a in apps.first { $0.target == a.target } ?? a }
    }

    /// What to pick from: every app by name, or those that answer what was typed, best first.
    public static func choices(_ apps: [SearchResult], query: String) -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return apps }
        return SearchRank.results(query: q, apps: apps, pages: [], files: [], home: "").filter { $0.kind == .app }
    }
}

/// macOS' own Settings pages, under their names and what people call them.
public enum SettingsPages {
    public struct Page {
        public let name: String
        public let words: [String]
        /// The pane's address on macOS 13 and later, and before.
        public let new: String
        public let old: String

        /// Quick Controls opens it too.
        public static let wifi = Page(name: "Wi-Fi", words: ["wifi", "wireless", "internet", "network"],
                                      new: "com.apple.wifi-settings-extension", old: "com.apple.preference.network")
    }

    public static let all: [Page] = [
        .wifi,
        Page(name: "Bluetooth", words: ["headphones", "airpods", "pair"], new: "com.apple.BluetoothSettings", old: "com.apple.preferences.Bluetooth"),
        Page(name: "Network", words: ["ethernet", "vpn", "dns", "proxy", "internet"], new: "com.apple.Network-Settings.extension", old: "com.apple.preference.network"),
        Page(name: "Notifications", words: ["alerts", "banners"], new: "com.apple.Notifications-Settings.extension", old: "com.apple.preference.notifications"),
        Page(name: "Sound", words: ["volume", "speakers", "microphone", "audio", "output", "input"], new: "com.apple.Sound-Settings.extension", old: "com.apple.preference.sound"),
        Page(name: "Focus", words: ["do not disturb", "dnd", "quiet"], new: "com.apple.Focus-Settings.extension", old: "com.apple.preference.notifications"),
        Page(name: "Screen Time", words: ["usage", "limits"], new: "com.apple.Screen-Time-Settings.extension", old: "com.apple.preference.screentime"),
        Page(name: "General", words: ["about", "software update", "storage", "language", "date", "time"], new: "com.apple.systempreferences.GeneralSettings", old: "com.apple.preference.general"),
        Page(name: "Software Update", words: ["update", "upgrade", "macos"], new: "com.apple.Software-Update-Settings.extension", old: "com.apple.preferences.softwareupdate"),
        Page(name: "Storage", words: ["disk", "space", "free up"], new: "com.apple.settings.Storage", old: "com.apple.preference.general"),
        Page(name: "Appearance", words: ["dark mode", "light mode", "theme", "accent", "colour", "color"], new: "com.apple.Appearance-Settings.extension", old: "com.apple.preference.general"),
        Page(name: "Accessibility", words: ["zoom", "voiceover", "contrast", "pointer"], new: "com.apple.Accessibility-Settings.extension", old: "com.apple.preference.universalaccess"),
        Page(name: "Control Centre", words: ["control center", "menu bar"], new: "com.apple.ControlCenter-Settings.extension", old: "com.apple.preference.dock"),
        Page(name: "Desktop & Dock", words: ["dock", "mission control", "stage manager", "hot corners"], new: "com.apple.Desktop-Settings.extension", old: "com.apple.preference.dock"),
        Page(name: "Displays", words: ["screen", "brightness", "resolution", "night shift", "monitor", "scaling"], new: "com.apple.Displays-Settings.extension", old: "com.apple.preference.displays"),
        Page(name: "Wallpaper", words: ["background", "desktop picture"], new: "com.apple.Wallpaper-Settings.extension", old: "com.apple.preference.desktopscreeneffect"),
        Page(name: "Screen Saver", words: ["screensaver"], new: "com.apple.ScreenSaver-Settings.extension", old: "com.apple.preference.desktopscreeneffect"),
        Page(name: "Battery", words: ["power", "energy", "low power", "charging"], new: "com.apple.Battery-Settings.extension", old: "com.apple.preference.battery"),
        Page(name: "Lock Screen", words: ["sleep", "password after", "screen off"], new: "com.apple.Lock-Screen-Settings.extension", old: "com.apple.preference.security"),
        Page(name: "Touch ID & Password", words: ["fingerprint", "login password"], new: "com.apple.Touch-ID-Settings.extension", old: "com.apple.preferences.password"),
        Page(name: "Users & Groups", words: ["accounts", "guest", "login"], new: "com.apple.Users-Groups-Settings.extension", old: "com.apple.preferences.users"),
        Page(name: "Passwords", words: ["keychain", "passkeys"], new: "com.apple.Passwords-Settings.extension", old: "com.apple.Passwords"),
        Page(name: "Internet Accounts", words: ["mail accounts", "google", "exchange"], new: "com.apple.Internet-Accounts-Settings.extension", old: "com.apple.preferences.internetaccounts"),
        Page(name: "Keyboard", words: ["shortcuts", "input sources", "dictation", "typing", "layout"], new: "com.apple.Keyboard-Settings.extension", old: "com.apple.preference.keyboard"),
        Page(name: "Mouse", words: ["pointer speed", "scroll direction"], new: "com.apple.Mouse-Settings.extension", old: "com.apple.preference.mouse"),
        Page(name: "Trackpad", words: ["gestures", "tap to click", "scroll"], new: "com.apple.Trackpad-Settings.extension", old: "com.apple.preference.trackpad"),
        Page(name: "Printers & Scanners", words: ["printer", "scanner", "print"], new: "com.apple.Print-Scan-Settings.extension", old: "com.apple.preference.printfax"),
        Page(name: "Privacy & Security", words: ["permissions", "camera", "microphone", "location", "filevault", "firewall", "full disk access"], new: "com.apple.settings.PrivacySecurity.extension", old: "com.apple.preference.security"),
        Page(name: "Login Items", words: ["startup", "start at login", "background items", "autostart"], new: "com.apple.LoginItems-Settings.extension", old: "com.apple.preferences.users"),
        Page(name: "Sharing", words: ["airdrop", "file sharing", "screen sharing", "remote login", "computer name"], new: "com.apple.Sharing-Settings.extension", old: "com.apple.preferences.sharing"),
        Page(name: "Date & Time", words: ["clock", "time zone", "timezone"], new: "com.apple.Date-Time-Settings.extension", old: "com.apple.preference.datetime"),
        Page(name: "Language & Region", words: ["locale", "translate", "format"], new: "com.apple.Localization-Settings.extension", old: "com.apple.Localization"),
        Page(name: "Time Machine", words: ["backup", "restore"], new: "com.apple.Time-Machine-Settings.extension", old: "com.apple.prefs.backup"),
        Page(name: "Siri", words: ["assistant", "voice", "spotlight"], new: "com.apple.Siri-Settings.extension", old: "com.apple.preference.speech"),
        Page(name: "Game Centre", words: ["game center", "games"], new: "com.apple.Game-Center-Settings.extension", old: "com.apple.preferences.internetaccounts"),
        Page(name: "Wallet & Apple Pay", words: ["cards", "payment"], new: "com.apple.WalletSettingsExtension", old: "com.apple.preferences.wallet"),
    ]

    /// The address that opens `page` on this macOS (`modern`: 13 or later).
    public static func address(_ page: Page, modern: Bool) -> String {
        "x-apple.systempreferences:" + (modern ? page.new : page.old)
    }

    public static func results(modern: Bool) -> [(result: SearchResult, words: [String])] {
        all.map { (SearchResult(kind: .page, name: $0.name, target: address($0, modern: modern)), $0.words) }
    }
}
