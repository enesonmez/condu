// The Wallpapers tab's rules, without the network or the desktop: the
// sections, each day's list for one, and the addresses; which picture the
// desktop shows; what is remembered of the user's own wallpaper; and which
// files may be deleted. A picture's name says which service has it: `OHR.…`
// Bing's picture of the day, `wh-…` Wallhaven, `ps-…` Unsplash photos
// (through Picsum). None of them is told anything about the user.

import Foundation

/// One row of chips in the tab, in this order.
public enum WallSection: String, CaseIterable, Equatable {
    case calm, anime, ghibli, nature, space, city, minimal, today, photos

    /// The name on its chip (in English: `tr` where shown).
    public var title: String {
        switch self {
        case .calm: return "Calm"
        case .anime: return "Anime"
        case .ghibli: return "Ghibli"
        case .nature: return "Nature"
        case .space: return "Space"
        case .city: return "City"
        case .minimal: return "Minimal"
        case .today: return "Today"
        case .photos: return "Photos"
        }
    }

    /// Wallhaven's kind (100 general, 010 anime) and what to look for. The
    /// anime ones leave out pictures of women, which keeps them to scenery.
    var search: (kind: String, query: String)? {
        switch self {
        case .calm: return ("010", "landscape -women")
        case .anime: return ("010", "anime -women")
        case .ghibli: return ("010", "studio ghibli")
        case .nature: return ("100", "nature landscape -women")
        case .space: return ("100", "space -women")
        case .city: return ("100", "cityscape -women")
        case .minimal: return ("100", "minimalism -women")
        case .today, .photos: return nil
        }
    }

    /// Whether the list can change within a day.
    public var changesAnyTime: Bool { self == .today }
}

public struct WallPicture: Codable, Equatable {
    /// Its name here; safe as (part of) a file name.
    public var id: String
    public var title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// A section's pictures as last fetched.
public struct WallListed: Codable, Equatable {
    /// The day they are for (see `Day.number`).
    public var day = 0
    public var pictures: [WallPicture] = []

    public init(day: Int = 0, pictures: [WallPicture] = []) {
        self.day = day
        self.pictures = pictures
    }
}

/// A size in pixels.
public struct PixelSize: Equatable {
    public var w: Int
    public var h: Int

    public init(_ w: Int, _ h: Int) {
        self.w = w
        self.h = h
    }
}

public enum WallSources {
    static let bing = "https://www.bing.com"
    /// Bing lists at most 8 days at a time, from up to 7 days back.
    static let bingPages = ["idx=0&n=8", "idx=7&n=8"]
    static let wallhaven = "https://wallhaven.cc/api/v1/search"
    static let picsum = "https://picsum.photos"
    static let photos = 24
    /// The most pictures taken from a service's list, which has 24 at most: a card is fetched for each.
    static let most = 64
    /// A section goes through this many pages of its best pictures, one a day.
    static let days = 30
    public static let thumb = PixelSize(320, 180)
    /// Asked for at least this much, however large the screen.
    static let enough = PixelSize(3840, 2160)
    /// A larger picture is refused.
    public static let mostBytes = 40 * 1024 * 1024

    /// Only plain names: an id becomes part of a path and of an address.
    public static func safeID(_ id: String) -> Bool {
        let known = ["OHR.", "wh-", "ps-"].contains { id.hasPrefix($0) }
        let plain = id.unicodeScalars.allSatisfy { c in
            c.isASCII && (CharacterSet.alphanumerics.contains(c) || c == "." || c == "_" || c == "-")
        }
        return known && id.utf8.count <= 120 && plain && !id.contains("..")
    }

    private static func picture(_ id: String, _ title: String) -> WallPicture? {
        safeID(id) ? WallPicture(id: id, title: title.trimmingCharacters(in: .whitespaces)) : nil
    }

    private static func list(_ v: Any?, _ key: String) -> [[String: Any]] {
        ((v as? [String: Any])?[key] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    }

    private static func text(_ v: [String: Any], _ key: String) -> String {
        v[key] as? String ?? ""
    }

    static func parseBing(_ v: Any?) -> [WallPicture] {
        list(v, "images").compactMap { i in
            let base = text(i, "urlbase")
            guard base.hasPrefix("/th?id=") else { return nil }
            return picture(String(base.dropFirst(7)), text(i, "title"))
        }
    }

    /// The pictures marked safe for work, and how many pages there are.
    static func parseWallhaven(_ v: Any?) -> (pictures: [WallPicture], pages: Int) {
        let pictures: [WallPicture] = list(v, "data").compactMap { i in
            let ext: String
            switch text(i, "file_type") {
            case "image/jpeg": ext = "jpg"
            case "image/png": ext = "png"
            default: return nil
            }
            let id = text(i, "id")
            let plain = id.utf8.count >= 4 && id.unicodeScalars.allSatisfy { $0.isASCII && CharacterSet.alphanumerics.contains($0) }
            guard plain, text(i, "purity") == "sfw" else { return nil }
            return picture("wh-\(id)-\(ext)", "")
        }
        let pages = (((v as? [String: Any])?["meta"] as? [String: Any])?["last_page"] as? NSNumber)?.intValue ?? 1
        return (pictures, clamp(pages, 1, days))
    }

    static func parsePicsum(_ v: Any?) -> [WallPicture] {
        (v as? [Any] ?? []).compactMap { $0 as? [String: Any] }.compactMap { i in
            guard let w = (i["width"] as? NSNumber)?.intValue, let h = (i["height"] as? NSNumber)?.intValue, w > h,
                  let id = UInt32(text(i, "id")) else { return nil }
            return picture("ps-\(id)", "Photo by \(text(i, "author"))")
        }
    }

    /// Each picture once, in order, up to `most`.
    static func onceEach(_ all: [WallPicture]) -> [WallPicture] {
        var seen = Set<String>()
        return Array(all.filter { seen.insert($0.id).inserted }.prefix(most))
    }

    /// The page for a day, and how many times all pages were gone through.
    static func page(of day: Int, pages: Int) -> (page: Int, round: Int) {
        (1 + ((day % pages) + pages) % pages, max(0, WallClock.floorDiv(day, pages)))
    }

    /// The shape asked for; the picture is then cut to the screen exactly.
    static func ratio(_ size: PixelSize) -> String {
        let r = Double(size.w) / Double(max(size.h, 1))
        return r < 1 ? "9x16" : (r > 2 ? "21x9" : "16x9")
    }

    static func wallhavenSearch(kind: String, query: String, page: Int, size: PixelSize) -> String {
        let w = min(size.w, enough.w), h = min(size.h, enough.h)
        return "\(wallhaven)?q=\(NetRules.encode(query))&categories=\(kind)&purity=100&sorting=favorites&atleast=\(w)x\(h)"
            + "&ratios=\(ratio(size))&page=\(page)"
    }

    /// Day `day`'s pictures of a section, today's own first. Empty when the
    /// service gave none; nil when it didn't answer. `json` fetches an
    /// address and gives what it holds.
    public static func fetch(_ section: WallSection, day: Int, size: PixelSize, json: (String) -> Any?) -> [WallPicture]? {
        if let (kind, query) = section.search {
            func ask(_ page: Int) -> (pictures: [WallPicture], pages: Int)? {
                json(wallhavenSearch(kind: kind, query: query, page: page, size: size)).map(parseWallhaven)
            }
            var (page, round) = self.page(of: day, pages: days)
            guard let first = ask(page) else { return nil }
            var pictures = first.pictures
            if first.pages < days {
                let right = self.page(of: day, pages: first.pages)
                round = right.round
                if right.page != page {
                    page = right.page
                    pictures = ask(page)?.pictures ?? []
                }
            }
            if !pictures.isEmpty {
                let by = round % pictures.count
                pictures = Array(pictures[by...] + pictures[..<by])
            }
            return onceEach(pictures)
        }
        if section == .photos {
            guard let got = json("\(picsum)/v2/list?page=\(page(of: day, pages: days).page)&limit=\(photos)") else { return nil }
            return onceEach(parsePicsum(got))
        }
        var all: [WallPicture] = []
        var answered = false
        for page in bingPages {
            guard let got = json("\(bing)/HPImageArchive.aspx?format=js&\(page)&mkt=en-US") else { continue }
            answered = true
            all += parseBing(got)
        }
        return answered ? onceEach(all) : nil
    }

    /// Where a picture is, at about this size (Wallhaven has the full one
    /// only) or as a small card.
    public static func address(_ id: String, size: PixelSize, small: Bool) -> String? {
        guard safeID(id) else { return nil }
        let s = small ? thumb : size
        if id.hasPrefix("wh-") {
            let rest = id.dropFirst(3)
            guard let dash = rest.firstIndex(of: "-") else { return nil }
            let name = rest[..<dash], ext = rest[rest.index(after: dash)...]
            guard name.count >= 2 else { return nil }
            let folder = name.prefix(2)
            return small ? "https://th.wallhaven.cc/lg/\(folder)/\(name).jpg" : "https://w.wallhaven.cc/full/\(folder)/wallhaven-\(name).\(ext)"
        }
        if id.hasPrefix("ps-") { return "\(picsum)/id/\(id.dropFirst(3))/\(s.w)/\(s.h).jpg" }
        return "\(bing)/th?id=\(id)_UHD.jpg&w=\(s.w)&h=\(s.h)&rs=1&c=4"
    }

    /// Starts as a JPEG or PNG does.
    public static func isPicture(_ bytes: Data) -> Bool {
        bytes.count > 1024 && (bytes.starts(with: [0xFF, 0xD8, 0xFF]) || bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
    }

    public static func fileName(_ id: String, size: PixelSize) -> String {
        "\(id)_\(size.w)x\(size.h).jpg"
    }

    /// Which picture a file of ours shows.
    public static func id(ofFile name: String) -> String? {
        guard name.hasSuffix(".jpg"), let under = name.dropLast(4).lastIndex(of: "_") else { return nil }
        let id = String(name[..<under])
        return safeID(id) ? id : nil
    }

    public static func listFile(_ s: WallSection) -> String {
        "list-\(s.rawValue).json"
    }

    /// The list to use for `day`: the one kept, when it is that day's (the
    /// picture of the day can change at any time, so it is always asked
    /// for); nil when a new one has to be fetched.
    public static func stillGood(_ known: WallListed, section: WallSection, day: Int) -> Bool {
        known.day == day && !known.pictures.isEmpty && !section.changesAnyTime
    }
}

/// A wallpaper in the tab.
public enum WallPick: Hashable {
    /// The user's own, from before ours.
    case yours
    case picture(String)

    /// For actions and for the tests to tell.
    public var name: String {
        switch self {
        case .yours: return "yours"
        case .picture(let id): return id
        }
    }

    public init(name: String) {
        self = name == "yours" ? .yours : .picture(name)
    }
}

/// What one screen shows.
public struct DeskSlot: Codable, Equatable {
    public var screen: String
    /// Empty when the screen shows no picture file.
    public var path: String
    /// How the picture is fitted to the screen, as macOS counts it; nil for "fill the screen".
    public var scaling: Int?
    public var clipping: Bool?

    public init(screen: String, path: String, scaling: Int? = nil, clipping: Bool? = nil) {
        self.screen = screen
        self.path = path
        self.scaling = scaling
        self.clipping = clipping
    }
}

/// Kept between runs.
public struct WallKept: Codable, Equatable {
    /// Where the user's own wallpaper is, screen by screen. Only the path is
    /// remembered: the file itself is never copied, moved or changed.
    public var yours: [DeskSlot] = []
    /// The last picture put up by itself.
    public var daily = ""
    /// Whether the user has picked another one since: then that one isn't handed on to a screen that comes later.
    public var byHand = false

    public init(yours: [DeskSlot] = [], daily: String = "", byHand: Bool = false) {
        self.yours = yours
        self.daily = daily
        self.byHand = byHand
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        yours = try c.decodeIfPresent([DeskSlot].self, forKey: .yours) ?? []
        daily = try c.decodeIfPresent(String.self, forKey: .daily) ?? ""
        byHand = try c.decodeIfPresent(Bool.self, forKey: .byHand) ?? false
    }
}

public enum WallDesk {
    /// Of the pictures Condu put up, this many of the newest stay on disk.
    /// macOS doesn't say what other Spaces show, and a Space whose picture
    /// was deleted would lose it.
    public static let keepRecent = 12
    /// The list is looked up again after this long (ms), and sooner after a failure.
    public static let freshMs = 2 * 60 * 60_000
    public static let retryMs = 20_000

    /// macOS says "done" at once when a picture is put up, and goes on
    /// reporting the old one for a moment (about 0.13 s where it was
    /// measured). So a change counts only once the desktop reports it:
    /// looked at this often, for at most this many times (5 seconds).
    public static let settleStep = 0.05
    public static let settleTries = 100

    /// Waits until `done` says so of what the desktop shows `now`; false
    /// when it never did. `pause` waits a step.
    public static func settled(_ done: ([DeskSlot]) -> Bool, now: () -> [DeskSlot], tries: Int = settleTries, pause: () -> Void) -> Bool {
        for i in 0..<max(1, tries) {
            if done(now()) { return true }
            if i + 1 < tries { pause() }
        }
        return false
    }

    /// Whether every screen (or every one of `screens`) shows this file.
    public static func allShow(_ slots: [DeskSlot], _ path: String, on screens: [String]? = nil) -> Bool {
        let asked = slots.filter { screens?.contains($0.screen) ?? true }
        return !asked.isEmpty && asked.allSatisfy { $0.path == path }
    }

    /// The screens that still show an older picture of ours than the last picture of the day: they weren't there when it
    /// went up, and macOS gave them back what they showed before. None once the user has picked one by hand.
    public static func behind(_ slots: [DeskSlot], _ kept: WallKept, folder: String) -> [String] {
        guard !kept.daily.isEmpty, !kept.byHand else { return [] }
        return slots.filter { s in ours(s.path, folder: folder).map { $0 != kept.daily } ?? false }.map(\.screen)
    }

    /// Whether the user's own wallpaper is back: every screen shows what it
    /// was asked to, or at least none shows a picture of ours any more.
    public static func ownIsBack(_ now: [DeskSlot], wanted: [DeskSlot], folder: String) -> Bool {
        guard !now.isEmpty else { return false }
        let asked = wanted.filter { !$0.path.isEmpty }
        let shown = !asked.isEmpty && asked.allSatisfy { w in now.contains { $0.screen == w.screen && $0.path == w.path } }
        return shown || current(now, folder: folder) == .yours
    }

    private static func parent(of path: String) -> String {
        (path as NSString).deletingLastPathComponent
    }

    /// The picture of ours a desktop path shows; nil for the user's own.
    public static func ours(_ path: String, folder: String) -> String? {
        guard !path.isEmpty, parent(of: path) == folder else { return nil }
        return WallSources.id(ofFile: (path as NSString).lastPathComponent)
    }

    public static func current(_ slots: [DeskSlot], folder: String) -> WallPick {
        for s in slots {
            if let id = ours(s.path, folder: folder) { return .picture(id) }
        }
        return .yours
    }

    /// Whether a screen shows something of the user's that isn't remembered
    /// yet. A screen without a picture never replaces one remembered before.
    static func isNewOwn(_ s: DeskSlot, _ kept: WallKept, folder: String) -> Bool {
        if s.path.isEmpty { return !kept.yours.contains { $0.screen == s.screen || !$0.path.isEmpty } }
        return ours(s.path, folder: folder) == nil && !kept.yours.contains(s)
    }

    /// `kept` with a screen's own picture in place of the one before.
    static func withOwn(_ kept: WallKept, _ own: DeskSlot) -> WallKept {
        var next = kept
        next.yours = kept.yours.filter { $0.screen != own.screen } + [own]
        return next
    }

    /// `kept` with the user's own wallpaper of every screen that shows one
    /// now; a screen that shows a picture of ours keeps what was remembered.
    public static func remember(_ slots: [DeskSlot], _ kept: WallKept, folder: String) -> WallKept {
        slots.filter { isNewOwn($0, kept, folder: folder) }.reduce(kept) { withOwn($0, $1) }
    }

    /// The user's own picture for every screen there is now; one that came
    /// later gets another screen's.
    public static func ownSlots(_ kept: WallKept, now: [DeskSlot]) -> [DeskSlot] {
        let any = kept.yours.first { !$0.path.isEmpty }
        return now.map { s in
            let own = kept.yours.first { $0.screen == s.screen } ?? any
            return DeskSlot(screen: s.screen, path: own?.path ?? "", scaling: own?.scaling, clipping: own?.clipping)
        }
    }

    /// The files in our folder that can go: only pictures we fetched that no
    /// screen shows and that are not among the newest, and only while macOS
    /// says what every screen shows. `files` are (name, when written).
    public static func canGo(_ files: [(name: String, written: Double)], slots: [DeskSlot], folder: String) -> [String] {
        let known = !slots.isEmpty && slots.allSatisfy { !$0.path.isEmpty }
        guard known else { return [] }
        let shown = Set(slots.filter { parent(of: $0.path) == folder }.map { ($0.path as NSString).lastPathComponent })
        let ours = files.filter { WallSources.id(ofFile: $0.name) != nil }.sorted { ($0.written, $0.name) > ($1.written, $1.name) }
        let recent = Set(ours.prefix(keepRecent).map { $0.name })
        return ours.filter { !recent.contains($0.name) && !shown.contains($0.name) }.map { $0.name }
    }

    /// Whether a file can be read without macOS asking the user first: it
    /// asks for the Desktop, Documents and Downloads folders, iCloud Drive
    /// and other drives. A card for the user's own wallpaper isn't worth
    /// that question.
    public static func readsWithoutAsking(_ path: String, home: String) -> Bool {
        guard path.hasPrefix("/"), !path.hasPrefix("/Volumes/"), !path.hasPrefix("/Network/") else { return false }
        for folder in ["Desktop", "Documents", "Downloads", "Library/Mobile Documents", "Library/CloudStorage"] {
            if path.hasPrefix("\(home)/\(folder)/") { return false }
        }
        return true
    }

    /// The small cards no section lists any more.
    public static func cardsToGo(_ files: [String], listed: [WallPicture]) -> [String] {
        let wanted = Set(listed.map { "\($0.id).jpg" })
        return files.filter { !wanted.contains($0) }
    }

    /// The cards in order: today's picture, the user's own under it, the rest.
    public static func cards(_ pictures: [WallPicture]) -> [WallPick] {
        var out = pictures.map { WallPick.picture($0.id) }
        out.insert(.yours, at: min(out.count, 1))
        return out
    }

    /// Whether a section's list is to be looked up again. `last`: when it
    /// was (ms), for which day, and whether that worked.
    public static func stale(_ last: (at: Int, day: Int, ok: Bool)?, now: Int, today: Int) -> Bool {
        guard let l = last else { return true }
        return l.day != today || now - l.at >= (l.ok ? freshMs : retryMs)
    }

    /// The same for the picture of the day. `ok` is false once it didn't work.
    public static func dailyDue(_ last: (at: Int, day: Int, section: WallSection, ok: Bool)?, now: Int, today: Int, section: WallSection) -> Bool {
        guard let l = last else { return true }
        return l.section != section || stale((l.at, l.day, l.ok), now: now, today: today)
    }
}

/// One change at a time; of the clicks made meanwhile the last one counts.
public struct WallChanges: Equatable {
    /// Being put up now.
    public private(set) var running: WallPick?
    public private(set) var next: WallPick?

    public init() {}

    /// The picture to start with now, if none is being put up.
    public mutating func click(_ pick: WallPick) -> WallPick? {
        if running == nil {
            running = pick
            return pick
        }
        next = running != pick ? pick : nil
        return nil
    }

    /// The running one is done; the one to go on with.
    public mutating func done() -> WallPick? {
        running = next
        next = nil
        return running
    }

    /// The card to mark: the one that will be on the desktop in the end.
    public var marked: WallPick? { next ?? running }
}

/// Colours for the island taken from the desktop's picture.
public enum WallColours {
    /// Hues are put into this many boxes; the fullest one wins.
    static let boxes = 24
    /// Less colour than this in all (0 to 1): a grey picture.
    static let grey = 0.02
    /// The accent is at least this light (0 to 255), so dark words read on it.
    public static let accentLight = 150.0
    /// How see-through the island stays.
    static let tintAlpha: UInt8 = 0xB8
    /// The picture is looked at this small.
    public static let lookPixels = 64

    /// The hue (degrees) there is most of, and how saturated it is there.
    /// `rgba`: four bytes a pixel.
    static func mainHue(_ rgba: [UInt8]) -> (hue: Double, saturation: Double)? {
        var box = [(w: Double, sin: Double, cos: Double, s: Double)](repeating: (0, 0, 0, 0), count: boxes)
        var n = 0.0
        var i = 0
        while i + 3 < rgba.count {
            let (h, s, v) = Theme.hsv(RGBA(rgba[i], rgba[i + 1], rgba[i + 2]))
            let w = s * v, a = h * .pi / 180
            let b = Int(h / 360 * Double(boxes)) % boxes
            box[b] = (box[b].w + w, box[b].sin + sin(a) * w, box[b].cos + cos(a) * w, box[b].s + s * w)
            n += 1
            i += 4
        }
        let total = box.reduce(0) { $0 + $1.w }
        guard n > 0, total / n >= grey else { return nil }
        // With its neighbours, so a colour on the edge of two boxes isn't halved.
        var best = (w: -1.0, sin: 0.0, cos: 0.0, s: 0.0)
        for i in 0..<boxes {
            var sum = (w: 0.0, sin: 0.0, cos: 0.0, s: 0.0)
            for d in [boxes - 1, 0, 1] {
                let b = box[(i + d) % boxes]
                sum = (sum.w + b.w, sum.sin + b.sin, sum.cos + b.cos, sum.s + b.s)
            }
            if sum.w > best.w { best = sum }
        }
        guard best.w > 0 else { return nil }
        var hue = atan2(best.sin, best.cos) * 180 / .pi
        if hue < 0 { hue += 360 }
        return (hue.truncatingRemainder(dividingBy: 360), best.s / best.w)
    }

    public static func lightness(_ c: RGBA) -> Double {
        0.299 * Double(c.r) + 0.587 * Double(c.g) + 0.114 * Double(c.b)
    }

    /// A dark island in the picture's own colour.
    public static func theme(of rgba: [UInt8]) -> Theme {
        guard let (hue, s) = mainHue(rgba) else {
            return Theme(tint: RGBA(0x1E, 0x1E, 0x21, tintAlpha), accent: RGBA(0xE4, 0xE4, 0xEA))
        }
        // Paler until it is light enough (pure blue is dark at its brightest).
        var accent = RGBA.white
        for i in 0..<20 {
            let c = Theme.rgb(h: hue, s: max(0, clamp(s, 0.45, 0.75) - 0.05 * Double(i)), v: 1)
            if lightness(c) >= accentLight {
                accent = c
                break
            }
        }
        let tint = Theme.rgb(h: hue, s: clamp(s, 0.3, 0.6), v: 0.17)
        return Theme(tint: RGBA(tint.r, tint.g, tint.b, tintAlpha), accent: accent)
    }
}
