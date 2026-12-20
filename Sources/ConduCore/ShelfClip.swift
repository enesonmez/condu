// The file shelf and the clipboard history (pure): what is on them, in which
// order, and what goes when there is too much.

import Foundation

/// The File shelf: files dropped on the island wait here until they are
/// dragged out again. Only where they are is kept; the files stay where they were.
public struct Shelf: Codable, Equatable {
    public static let most = 60

    public var paths: [String]
    /// What dragging out does: move (the file leaves the shelf) or copy (it stays).
    public var move: Bool

    public init(paths: [String] = [], move: Bool = false) {
        self.paths = paths
        self.move = move
    }

    /// Adds what isn't there yet, the newest first; gives back how many were new.
    @discardableResult
    public mutating func add(_ new: [String]) -> Int {
        var added = 0
        for p in new where !p.isEmpty && !paths.contains(p) {
            guard paths.count < Shelf.most else { break }
            paths.insert(p, at: added)
            added += 1
        }
        return added
    }

    /// Without the files that are no longer where they were. Those on a disk that is away stay: they come back with it.
    public mutating func dropMissing(exists: (String) -> Bool) -> Bool {
        let before = paths.count
        paths.removeAll { !exists($0) && !Shelf.isAway($0, exists: exists) }
        return paths.count != before
    }

    /// Whether `path` is on a disk that isn't there just now: a stick that was pulled out, a server out of reach.
    public static func isAway(_ path: String, exists: (String) -> Bool) -> Bool {
        let parts = path.split(separator: "/", maxSplits: 2)
        return parts.count == 3 && parts[0] == "Volumes" && !exists("/Volumes/\(parts[1])")
    }
}

public struct ClipItem: Codable, Equatable {
    public enum Kind: String, Codable {
        case text, link, image, files
    }

    public var id: Int
    public var kind: Kind
    /// The text or the link; files: their paths, one a line; sealed text: what `Seal` made of it.
    public var text: String
    /// A picture's file name in the clipboard folder.
    public var file: String
    public var bytes: Int
    public var width: Int
    public var height: Int
    public var pinned: Bool
    public var atMs: Int
    /// Copied as private (a password manager): the text is sealed on disk and hidden in the list.
    public var secret: Bool
    /// What tells two copies of the same thing apart from different things, where that isn't the text
    /// itself (a picture, sealed text). Empty for the rest; older histories repeat the text here.
    public var mark: String

    public init(id: Int = 0, kind: Kind, text: String = "", file: String = "", bytes: Int = 0, width: Int = 0, height: Int = 0,
                pinned: Bool = false, atMs: Int = 0, secret: Bool = false, mark: String = "") {
        self.id = id
        self.kind = kind
        self.text = text
        self.file = file
        self.bytes = bytes
        self.width = width
        self.height = height
        self.pinned = pinned
        self.atMs = atMs
        self.secret = secret
        self.mark = mark
    }

    func isSame(as other: ClipItem) -> Bool {
        kind == other.kind && (mark.isEmpty || other.mark.isEmpty ? text == other.text : mark == other.mark)
    }

    public var paths: [String] { kind == .files ? text.split(separator: "\n").map(String.init) : [] }

    /// Whether `text` is one link and nothing else.
    public static func isLink(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.contains(where: \.isWhitespace), t.count <= 2000 else { return false }
        let low = t.lowercased()
        return (low.hasPrefix("http://") || low.hasPrefix("https://")) && URL(string: t)?.host?.isEmpty == false
    }
}

/// Clipboard history: newest first, pinned items kept, unpinned capped.
public struct ClipStore: Codable, Equatable {
    public enum Tab: String, CaseIterable {
        case all, text, links, pictures, files, pinned
    }

    public private(set) var items: [ClipItem] = []
    private var lastID = 0

    public init() {}

    enum CodingKeys: String, CodingKey { case items, lastID }

    /// Puts a new copy first. The same thing copied again moves up instead of
    /// appearing twice. Gives back the picture files that are no longer needed.
    @discardableResult
    public mutating func add(_ new: ClipItem, maxItems: Int, maxImageBytes: Int) -> [String] {
        var item = new
        var dropped: [String] = []
        if let i = items.firstIndex(where: { $0.isSame(as: item) }) {
            let old = items.remove(at: i)
            item.id = old.id
            item.pinned = old.pinned
            // The old copy's picture is the same one: the new file is not needed.
            if !old.file.isEmpty, old.file != item.file {
                if !item.file.isEmpty { dropped.append(item.file) }
                item.file = old.file
            }
        } else {
            lastID += 1
            item.id = lastID
        }
        items.insert(item, at: 0)
        dropped += trim(maxItems: maxItems, maxImageBytes: maxImageBytes)
        return dropped
    }

    /// Takes the oldest unpinned away until the limits hold.
    public mutating func trim(maxItems: Int, maxImageBytes: Int) -> [String] {
        var dropped: [String] = []
        func unpinned(_ list: [ClipItem]) -> Int { list.filter { !$0.pinned }.count }
        while unpinned(items) > max(1, maxItems), let i = items.lastIndex(where: { !$0.pinned }) {
            if !items[i].file.isEmpty { dropped.append(items[i].file) }
            items.remove(at: i)
        }
        func imageBytes(_ list: [ClipItem]) -> Int { list.filter { $0.kind == .image }.reduce(0) { $0 + $1.bytes } }
        while imageBytes(items) > maxImageBytes, let i = items.lastIndex(where: { $0.kind == .image && !$0.pinned }) {
            dropped.append(items[i].file)
            items.remove(at: i)
        }
        return dropped.filter { !$0.isEmpty }
    }

    public mutating func remove(_ id: Int) -> String? {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return nil }
        let file = items[i].file
        items.remove(at: i)
        return file.isEmpty ? nil : file
    }

    public mutating func togglePin(_ id: Int) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].pinned.toggle()
    }

    /// Clears what is not pinned; gives back the picture files to delete.
    public mutating func clear() -> [String] {
        let gone = items.filter { !$0.pinned }.map(\.file).filter { !$0.isEmpty }
        items.removeAll { !$0.pinned }
        return gone
    }

    public func item(_ id: Int) -> ClipItem? { items.first { $0.id == id } }

    /// What a tab shows for what is typed into its search. Secret text is never searched.
    public func shown(_ tab: Tab, query: String) -> [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespaces).folded
        return items.filter { item in
            switch tab {
            case .all: break
            case .text: if item.kind != .text { return false }
            case .links: if item.kind != .link { return false }
            case .pictures: if item.kind != .image { return false }
            case .files: if item.kind != .files { return false }
            case .pinned: if !item.pinned { return false }
            }
            if q.isEmpty { return true }
            if item.secret || item.kind == .image { return false }
            return item.text.folded.contains(q)
        }
    }

    /// The picture files the list still needs.
    public var files: Set<String> { Set(items.map(\.file).filter { !$0.isEmpty }) }
}

/// A countdown: runs, pauses, ends. Times are ms of the wall clock, which
/// also goes on while the Mac sleeps.
public struct Countdown: Codable, Equatable {
    public enum State: String, Codable {
        case idle, running, paused, ended
    }

    public static let longest = 24 * 60 * 60 * 1000

    public private(set) var state = State.idle
    /// What it was set to.
    public private(set) var totalMs: Int
    private var endsAtMs = 0
    private var leftMs = 0

    public init(minutes: Int = 5) {
        totalMs = minutes * 60_000
    }

    public mutating func set(ms: Int) {
        guard state == .idle || state == .ended else { return }
        totalMs = clamp(ms, 60_000, Countdown.longest)
        state = .idle
    }

    public mutating func start(now: Int) {
        switch state {
        case .idle, .ended:
            endsAtMs = now + totalMs
            state = .running
        case .paused:
            endsAtMs = now + leftMs
            state = .running
        case .running: break
        }
    }

    public mutating func pause(now: Int) {
        guard state == .running else { return }
        leftMs = max(0, endsAtMs - now)
        state = .paused
    }

    public mutating func reset() {
        state = .idle
    }

    public func left(now: Int) -> Int {
        switch state {
        case .idle: return totalMs
        case .running: return max(0, endsAtMs - now)
        case .paused: return leftMs
        case .ended: return 0
        }
    }

    /// 0 to 1: how much of it is over.
    public func progress(now: Int) -> Double {
        totalMs > 0 ? 1 - Double(left(now: now)) / Double(totalMs) : 0
    }

    /// True once, when a running countdown has reached its end.
    public mutating func tick(now: Int) -> Bool {
        guard state == .running, now >= endsAtMs else { return false }
        state = .ended
        return true
    }

    /// "4:59", "1:02:03".
    public static func text(ms: Int) -> String {
        let s = (ms + 999) / 1000
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
