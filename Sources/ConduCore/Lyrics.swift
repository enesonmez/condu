// Synced lyrics from LRCLIB (opt-in: `[music] lyrics = true`). The pure
// part: reading the timed lines, which line is being sung, and what is
// asked of the service. Only the song's name, artist, album and length are
// sent.

import Foundation

public struct LyricLine: Equatable {
    public var atMs: Int
    public var text: String

    public init(atMs: Int, text: String) {
        self.atMs = atMs
        self.text = text
    }
}

/// What is known about a track when asking for its lyrics.
public struct TrackQuery: Hashable {
    public var title: String
    public var artist: String
    public var album: String
    public var durationMs: Int

    public init(title: String, artist: String, album: String = "", durationMs: Int = 0) {
        self.title = title
        self.artist = artist
        self.album = album
        self.durationMs = durationMs
    }
}

public enum Lyrics {
    /// A search hit must be this close to the track length to count.
    static let durationSlackMs = 3000.0
    /// The latest a line can be (about 49 days): later stamps stop there.
    static let latestMs = Int(UInt32.max)
    static let base = "https://lrclib.net/api"

    /// Reads "[mm:ss]", "[mm:ss.xx]" and "[mm:ss.xxx]" stamps (several per
    /// line allowed). Lines without a valid stamp, like "[ar:...]", are left out.
    public static func parse(_ s: String) -> [LyricLine] {
        var out: [LyricLine] = []
        var offset = 0
        let body = s.hasPrefix("\u{feff}") ? String(s.dropFirst()) : s
        for piece in body.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" }) {
            let raw = piece.hasSuffix("\r") ? piece.dropLast() : piece
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("[offset:"), trimmed.hasSuffix("]") {
                if let ms = Int32(trimmed.dropFirst(8).dropLast().trimmingCharacters(in: .whitespaces)) { offset = Int(ms) }
                continue
            }
            var rest = Substring(raw)
            var stamps: [Int] = []
            while true {
                let lead = rest.drop { $0 == " " || $0 == "\t" }
                guard lead.hasPrefix("["), let end = lead.firstIndex(of: "]"), let ms = stamp(lead[lead.index(after: lead.startIndex)..<end])
                else { break }
                stamps.append(ms)
                rest = lead[lead.index(after: end)...]
            }
            let text = rest.trimmingCharacters(in: .whitespaces)
            out += stamps.map { LyricLine(atMs: $0, text: text) }
        }
        // A stable order: lines at the same moment stay as written.
        out = out.enumerated().sorted { ($0.element.atMs, $0.offset) < ($1.element.atMs, $1.offset) }.map { $0.element }
        // Positive offsets bring the text forward. Sorted before clamping at zero.
        if offset != 0 {
            for i in out.indices { out[i].atMs = clamp(out[i].atMs - offset, 0, latestMs) }
        }
        return out
    }

    static func stamp(_ t: Substring) -> Int? {
        func digits(_ s: Substring) -> Bool { !s.isEmpty && s.utf8.allSatisfy { $0 >= 48 && $0 <= 57 } }
        guard let colon = t.firstIndex(of: ":") else { return nil }
        let mm = Substring(t[..<colon].trimmingCharacters(in: .whitespaces))
        let rest = t[t.index(after: colon)...]
        guard digits(mm), !rest.hasSuffix(".") else { return nil }
        let dot = rest.firstIndex(of: ".")
        let ss = dot.map { rest[..<$0] } ?? rest
        let frac = dot.map { rest[rest.index(after: $0)...] } ?? ""
        guard digits(ss), let minutes = UInt32(mm), let seconds = Int(ss), seconds < 60, frac.isEmpty || digits(frac) else { return nil }
        let fracMs: Int
        switch frac.count {
        case 0: fracMs = 0
        case 1: fracMs = (Int(frac) ?? 0) * 100
        case 2: fracMs = (Int(frac) ?? 0) * 10
        default: fracMs = Int(frac.prefix(3)) ?? 0
        }
        let ms = Int(minutes) * 60_000 + seconds * 1000 + fracMs
        return ms <= latestMs ? ms : nil
    }

    /// The line being sung at `posMs`: the last one that has started.
    public static func currentLine(_ lines: [LyricLine], at posMs: Int) -> Int? {
        var lo = 0, hi = lines.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if lines[mid].atMs <= posMs { lo = mid + 1 } else { hi = mid }
        }
        return lo > 0 ? lo - 1 : nil
    }

    /// Words that mark a bracketed part of a video title as noise, as in
    /// "(Official Video)" or "[Lyrics]".
    static let titleNoise = ["official", "video", "audio", "lyric", "visuali", "remaster"]

    static func stripNoise(_ s: String) -> String {
        var out = ""
        var rest = Substring(s)
        while let i = rest.firstIndex(where: { $0 == "(" || $0 == "[" }) {
            let close: Character = rest[i] == "(" ? ")" : "]"
            guard let j = rest[i...].firstIndex(of: close) else { break }
            let inner = rest[rest.index(after: i)..<j].lowercased()
            out += rest[..<i]
            let short = inner.split { !($0.isLetter || $0.isNumber) }.contains { ["hd", "4k", "mv"].contains(String($0)) }
            if !short, !titleNoise.contains(where: { inner.contains($0) }) { out += rest[i...j] }
            rest = rest[rest.index(after: j)...]
        }
        out += rest
        return out.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Song and artist from a video-style title: "Artist - Song (Official
    /// Video)" by channel "ArtistVEVO" becomes ("Song", "Artist"). Used for
    /// a second search when the plain title and artist find nothing.
    public static func cleanTerms(title: String, artist: String) -> (title: String, artist: String) {
        var t = stripNoise(title)
        if let bar = t.range(of: " | ") { t = t[..<bar.lowerBound].trimmingCharacters(in: .whitespaces) }
        var a = artist.trimmingCharacters(in: .whitespaces)
        while a.hasSuffix(" - Topic") { a = String(a.dropLast(8)) }
        if a.utf8.count > 4, a.lowercased().hasSuffix("vevo") { a = a.dropLast(4).trimmingCharacters(in: .whitespaces) }
        var best: (left: Substring, right: Substring)?
        for sep in [" - ", " – ", " — "] {
            guard let r = t.range(of: sep) else { continue }
            let left = t[..<r.lowerBound]
            if best == nil || left.utf8.count < best!.left.utf8.count { best = (left, t[r.upperBound...]) }
        }
        if let b = best {
            a = b.left.trimmingCharacters(in: .whitespaces)
            t = b.right.trimmingCharacters(in: .whitespaces)
        }
        return (t, a)
    }

    // MARK: Asking the service

    static func exactAddress(_ q: TrackQuery) -> String {
        "\(base)/get?artist_name=\(NetRules.encode(q.artist))&track_name=\(NetRules.encode(q.title))"
            + "&album_name=\(NetRules.encode(q.album))&duration=\(q.durationMs / 1000)"
    }

    static func searchAddress(title: String, artist: String) -> String {
        "\(base)/search?artist_name=\(NetRules.encode(artist))&track_name=\(NetRules.encode(title))"
    }

    static func synced(_ v: Any?) -> [LyricLine]? {
        guard let text = (v as? [String: Any])?["syncedLyrics"] as? String else { return nil }
        let lines = parse(text)
        return lines.isEmpty ? nil : lines
    }

    private static func search(title: String, artist: String, durationMs: Int, json: (String) -> Any?) -> [LyricLine] {
        guard let hits = json(searchAddress(title: title, artist: artist)) as? [Any] else { return [] }
        for hit in hits {
            let d = (((hit as? [String: Any])?["duration"] as? NSNumber)?.doubleValue ?? 0) * 1000
            guard durationMs == 0 || abs(d - Double(durationMs)) <= durationSlackMs else { continue }
            if let lines = synced(hit) { return lines }
        }
        return []
    }

    /// The timed lines of a track; empty when the service has none. `json`
    /// fetches an address and gives what it holds.
    public static func lookUp(_ q: TrackQuery, json: (String) -> Any?) -> [LyricLine] {
        if let lines = synced(json(exactAddress(q))) { return lines }
        let found = search(title: q.title, artist: q.artist, durationMs: q.durationMs, json: json)
        if !found.isEmpty { return found }
        let (t, a) = cleanTerms(title: q.title, artist: q.artist)
        if (t, a) == (q.title, q.artist) || t.isEmpty { return found }
        return search(title: t, artist: a, durationMs: q.durationMs, json: json)
    }
}
