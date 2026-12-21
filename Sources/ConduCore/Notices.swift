// The notifications the Mac holds, as the Notifications tab lists them:
// grouped by app, newest first. Reading them out of Notification Centre is
// the adapter's work (`NoticeSource`); here is what is done with them, and
// how one of the centre's records is read.

import Foundation

public struct Notice: Equatable {
    /// The centre's own number for it; Condu's own notices count down from -1.
    public var id: Int
    /// The app's bundle identifier ("com.apple.mail").
    public var appID: String
    public var app: String
    public var title: String
    public var body: String
    /// Seconds since 1970.
    public var at: Double

    public init(id: Int, appID: String, app: String, title: String, body: String, at: Double) {
        self.id = id
        self.appID = appID
        self.app = app
        self.title = title
        self.body = body
        self.at = at
    }
}

public struct NoticeStore: Equatable {
    public private(set) var items: [Notice] = []
    /// Closed in the tab, with the time each came: not shown again while the centre still holds them. The time tells
    /// them from a new one that got a closed one's number (the centre may give a number again once it is free).
    public private(set) var closed: [Int: Double] = [:]
    /// Listed, and not seen yet in the open tab: the closed island counts them.
    public private(set) var unseen: Set<Int> = []

    public init(closed: [Int: Double] = [:]) {
        self.closed = closed
    }

    /// Adds or refreshes one; true when it was not there before.
    @discardableResult
    public mutating func upsert(_ n: Notice) -> Bool {
        if let at = closed[n.id] {
            guard at != n.at else { return false }
            closed[n.id] = nil
        }
        if let i = items.firstIndex(where: { $0.id == n.id }) {
            items[i] = n
            return false
        }
        items.append(n)
        // Condu's own are kept by Condu: the oldest go beyond the same number the centre's are cut to.
        if n.id < 0 {
            let own = items.filter { $0.id < 0 }
            if own.count > Notices.most, let oldest = own.min(by: { ($0.at, -$0.id) < ($1.at, -$1.id) }) {
                items.removeAll { $0.id == oldest.id }
                unseen.remove(oldest.id)
            }
        }
        return true
    }

    /// Takes one off the list. The centre itself is not changed.
    public mutating func close(_ id: Int) {
        if let n = items.first(where: { $0.id == id }) { closed[id] = n.at }
        items.removeAll { $0.id == id }
        unseen.remove(id)
    }

    public mutating func closeAll() {
        for n in items { closed[n.id] = n.at }
        items = []
        unseen = []
    }

    /// Those listed are counted as not seen yet.
    public mutating func markUnseen(_ ids: [Int]) {
        unseen.formUnion(ids.filter { id in items.contains { $0.id == id } })
    }

    /// The tab was looked at: everything listed is seen.
    public mutating func seeAll() {
        unseen = []
    }

    /// Items per app, newest first; apps ordered by their newest item.
    public func grouped() -> [(app: String, items: [Notice])] {
        let sorted = items.sorted { ($0.at, $0.id) > ($1.at, $1.id) }
        var out: [(app: String, items: [Notice])] = []
        for n in sorted {
            if let i = out.firstIndex(where: { $0.app == n.app }) { out[i].items.append(n) } else { out.append((n.app, [n])) }
        }
        return out
    }

    /// Takes in what the centre holds now: what it no longer has goes (it
    /// was dismissed there), Condu's own stay. Gives back the new ones.
    public mutating func sync(_ current: [Notice]) -> [Notice] {
        let ids = Set(current.map { $0.id })
        items.removeAll { $0.id >= 0 && !ids.contains($0.id) }
        // Read or dismissed elsewhere: no longer counted.
        unseen = unseen.filter { $0 < 0 || ids.contains($0) }
        closed = closed.filter { $0.key < 0 || ids.contains($0.key) }
        return current.filter { upsert($0) }
    }

    /// The centre can't be read, or is not to be: what it held goes, and which of it were closed is kept.
    public mutating func dropCentre() {
        items.removeAll { $0.id >= 0 }
        unseen = unseen.filter { $0 < 0 }
    }
}

public enum Notices {
    /// The badge on the closed island counts at most this many.
    public static let badgeMost = 9
    /// The second click on "Clear all" within this long does it (ms).
    public static let clearConfirmMs = 3000
    /// Most notices of the centre (its read is cut to this) and, as well, of Condu's own that are kept; the oldest go.
    public static let most = 200
    /// How long after a change in the centre's file it is read again (seconds).
    public static let settle = 0.6

    /// Whether notifications from `app` are muted (exact name, any case).
    public static func isMuted(_ app: String, _ muted: [String]) -> Bool {
        muted.contains { $0.caseInsensitiveCompare(app) == .orderedSame }
    }

    /// The muted list with `app` added (unless it is already there).
    public static func muted(_ muted: [String], with app: String) -> [String] {
        isMuted(app, muted) ? muted : muted + [app]
    }

    /// Those that should pop up: new since the last look, not muted, and
    /// only after the first look (what was already there at the start isn't news).
    public static func popups(_ fresh: [Notice], muted: [String], primed: Bool) -> [Notice] {
        primed ? fresh.filter { !isMuted($0.app, muted) } : []
    }

    /// Two or more spaces and letters nobody sees in a row. Mails are filled up with hundreds of them, so that only their first
    /// line shows in a preview, and they take far longer to draw than words. (One alone stays: it joins emoji and letters.)
    private static let filler = "[\\s\\u00A0\\u00AD\\u034F\\u200B-\\u200D\\u2060\\uFEFF]{2,}"

    /// One record of the centre's database as a notice. `data` is the
    /// record's property list, already read; `delivered` its date in the
    /// centre's own count (seconds since 2001). Nil for one without words.
    public static func read(id: Int, appID: String, data: [String: Any], delivered: Double?, appName: (String) -> String) -> Notice? {
        let req = data["req"] as? [String: Any] ?? [:]
        func text(_ key: String) -> String {
            // Words come as text, or as a list whose first is the text.
            let s = req[key] as? String ?? (req[key] as? [Any])?.first as? String ?? ""
            return s.replacingOccurrences(of: filler, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var title = text("titl"), body = text("body")
        let sub = text("subt")
        if title.isEmpty {
            title = sub
        } else if !sub.isEmpty {
            body = body.isEmpty ? sub : sub + "\n" + body
        }
        guard !title.isEmpty || !body.isEmpty else { return nil }
        // (A date no calendar has would be too big for an Int later.)
        let since2001 = [delivered, (data["date"] as? NSNumber)?.doubleValue].compactMap { $0 }.first { abs($0) < 1e11 } ?? 0
        let bundle = (data["app"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? appID
        // (Two lines are shown of it.)
        return Notice(id: id, appID: bundle, app: appName(bundle), title: String(title.prefix(200)), body: String(body.prefix(300)),
                      at: since2001 + 978_307_200)
    }

    /// A name for an app nobody could name: the last part of its identifier.
    public static func fallbackName(_ appID: String) -> String {
        let last = appID.split(separator: ".").last.map(String.init) ?? appID
        return last.isEmpty ? appID : last.prefix(1).uppercased() + last.dropFirst()
    }
}
