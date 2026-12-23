// What plays in Music or Spotify, as the Music tab shows it: reading what
// the players say about themselves, where playback is right now, which of
// the two to show, and the few things asked of a player (play, pause, next,
// previous, a place in the song, its volume). The asking itself is the
// adapter's (`MusicSource`).

import Foundation

public enum MusicPlayer: String, CaseIterable, Equatable {
    case music, spotify

    /// The app's identifier.
    public var bundleID: String {
        self == .music ? "com.apple.Music" : "com.spotify.client"
    }

    /// The name the user knows it by: Apple's has one in each language.
    public var appName: String {
        self == .music ? tr("Music") : "Spotify"
    }

    /// The notice the player sends to every app when what plays changes.
    public var notice: String {
        self == .music ? "com.apple.Music.playerInfo" : "com.spotify.client.PlaybackStateChanged"
    }
}

/// What a player plays, as last heard.
public struct Track: Equatable {
    public var player: MusicPlayer
    public var title = ""
    public var artist = ""
    public var album = ""
    public var durationMs = 0
    /// Where playback was at `updatedAtMs`.
    public var positionMs = 0
    public var playing = false
    /// On a clock that only counts up.
    public var updatedAtMs = 0
    /// When the player last said something by itself, on the same clock; asked, it keeps this.
    public var heardAtMs = 0
    /// The player's own volume, 0 to 100; nil when not known.
    public var volume: Int?
    /// Where the cover is, when the player gives an address (Spotify).
    public var artAddress = ""

    public init(player: MusicPlayer) {
        self.player = player
    }

    /// What tells one song from another.
    public var key: String { "\(player.rawValue)\u{1f}\(title)\u{1f}\(artist)\u{1f}\(album)" }

    public var query: TrackQuery { TrackQuery(title: title, artist: artist, album: album, durationMs: durationMs) }
}

public enum MusicCommand: Equatable {
    case playPause
    case next
    case previous
    /// A place in the song, in seconds.
    case seek(Double)
    /// The player's own volume, 0 to 100.
    case volume(Int)
}

public enum MusicLogic {
    /// How far back a late report may pull the shown time before it counts as a real seek.
    static let backJitterMs = 1500
    /// A step back in the song starts it again; pressed within this long of its start, it goes to the one before.
    public static let restartMs = 3000

    /// Where playback is at `nowMs`: frozen while paused, moving on while
    /// playing, never past the end.
    public static func position(_ t: Track, nowMs: Int) -> Int {
        var pos = t.positionMs
        if t.playing { pos += max(0, nowMs - t.updatedAtMs) }
        return t.durationMs > 0 ? min(pos, t.durationMs) : max(0, pos)
    }

    /// The position to show: while playing, a small step back (a report
    /// arriving late) is held until the estimate catches up, so the time
    /// never ticks back and forth; a real seek moves at once.
    public static func steady(lastShown: Int?, estimate: Int, playing: Bool) -> Int {
        if let p = lastShown, playing, estimate < p, p - estimate <= backJitterMs { return p }
        return estimate
    }

    /// "3:05", "1:02:09".
    public static func timeText(_ ms: Int) -> String {
        let s = max(0, ms) / 1000
        let (h, m, sec) = (s / 3600, (s / 60) % 60, s % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    /// What is left, counted in whole seconds: it changes together with the time that has passed.
    public static func leftMs(duration: Int, shown: Int) -> Int {
        max(0, duration / 1000 - shown / 1000) * 1000
    }

    /// Which player to show: the one the user chose when it has something;
    /// else one that plays (the one heard from last); else the one heard from last.
    public static func pick(_ tracks: [Track], preferred: String) -> Track? {
        if let chosen = MusicPlayer(rawValue: preferred), let t = tracks.first(where: { $0.player == chosen }) { return t }
        // (Neither heard from yet: always the same one.)
        func rank(_ t: Track) -> (Int, Int, Int) { (t.playing ? 1 : 0, t.heardAtMs, t.player == .music ? 1 : 0) }
        return tracks.max { rank($0) < rank($1) }
    }

    /// A number as a player gives it; nil for one no song has ("inf", 1e300), which would be too big for an Int.
    private static func number(_ v: Any?) -> Double? {
        let n = (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) }
        return n.flatMap { abs($0) < 1e12 ? $0 : nil }
    }

    /// What a player's notice says. Nil when it says the player has stopped
    /// or was quit: then nothing plays there.
    public static func read(notice info: [String: Any], from player: MusicPlayer, nowMs: Int) -> Track? {
        let state = (info["Player State"] as? String ?? "").lowercased()
        guard state == "playing" || state == "paused" else { return nil }
        var t = Track(player: player)
        t.title = info["Name"] as? String ?? ""
        t.artist = info["Artist"] as? String ?? ""
        t.album = info["Album"] as? String ?? ""
        t.playing = state == "playing"
        t.updatedAtMs = nowMs
        t.heardAtMs = nowMs
        switch player {
        case .music:
            t.durationMs = Int(number(info["Total Time"]) ?? 0)
        case .spotify:
            t.durationMs = Int(number(info["Duration"]) ?? 0)
            t.positionMs = Int((number(info["Playback Position"]) ?? 0) * 1000)
        }
        guard !t.title.isEmpty || !t.artist.isEmpty else { return nil }
        return t
    }

    /// What a player answered when asked itself: `values` are, in order,
    /// its state ("playing"…), the position in seconds, the length (seconds
    /// for Music, milliseconds for Spotify), its volume, the song's name,
    /// artist and album, and (Spotify) the cover's address.
    public static func read(answer values: [Any], from player: MusicPlayer, nowMs: Int) -> Track? {
        guard values.count >= 7, let state = (values[0] as? String)?.lowercased(), state.contains("play") || state.contains("pause") else { return nil }
        var t = Track(player: player)
        t.playing = state.contains("play")
        t.positionMs = Int((number(values[1]) ?? 0) * 1000)
        let length = number(values[2]) ?? 0
        t.durationMs = Int(player == .music ? length * 1000 : length)
        t.volume = number(values[3]).map { clamp(Int($0.rounded()), 0, 100) }
        t.title = values[4] as? String ?? ""
        t.artist = values[5] as? String ?? ""
        t.album = values[6] as? String ?? ""
        if values.count > 7, let art = values[7] as? String, NetRules.allowed(art) { t.artAddress = art }
        t.updatedAtMs = nowMs
        return t
    }

    /// A notice says less than the player's own answer: what was known of
    /// the same song is kept (its place, the volume, the cover's address).
    public static func merged(_ fresh: Track, over old: Track?, nowMs: Int) -> Track {
        guard let old = old, old.key == fresh.key else { return fresh }
        var t = fresh
        if fresh.player == .music {
            // Music's notice doesn't say where playback is: carry on from where it was.
            t.positionMs = position(old, nowMs: nowMs)
        }
        if t.volume == nil { t.volume = old.volume }
        if t.artAddress.isEmpty { t.artAddress = old.artAddress }
        if t.durationMs == 0 { t.durationMs = old.durationMs }
        return t
    }

    /// The change a button makes at once, before the player says so itself.
    public static func after(_ command: MusicCommand, _ t: Track, nowMs: Int) -> Track {
        var out = t
        out.positionMs = position(t, nowMs: nowMs)
        out.updatedAtMs = nowMs
        switch command {
        case .playPause: out.playing.toggle()
        case .seek(let seconds): out.positionMs = clamp(Int(seconds * 1000), 0, max(0, t.durationMs))
        case .volume(let v): out.volume = clamp(v, 0, 100)
        case .previous: if out.positionMs > restartMs { out.positionMs = 0 }
        case .next: break
        }
        return out
    }

    // MARK: What is said to a player (AppleScript)

    /// Asks a player what it plays. Never waits long for one that doesn't answer.
    public static func askScript(_ player: MusicPlayer) -> String {
        let extra = player == .spotify ? ", artwork url of t" : ""
        return """
        with timeout of 2 seconds
        tell application id "\(player.bundleID)"
        if player state is stopped then return {"stopped"}
        set t to current track
        return {(player state as text), player position, duration of t, sound volume, name of t, artist of t, album of t\(extra)}
        end tell
        end timeout
        """
    }

    public static func script(_ command: MusicCommand, for player: MusicPlayer) -> String {
        let line: String
        switch command {
        case .playPause: line = "playpause"
        case .next: line = "next track"
        case .previous: line = "previous track"
        case .seek(let seconds): line = "set player position to \(String(format: "%.1f", max(0, seconds)))"
        case .volume(let v): line = "set sound volume to \(clamp(v, 0, 100))"
        }
        return "with timeout of 2 seconds\ntell application id \"\(player.bundleID)\" to \(line)\nend timeout"
    }

    /// The cover of what Music plays, as the bytes of a picture.
    public static let artScript = """
    with timeout of 2 seconds
    tell application id "com.apple.Music" to return raw data of artwork 1 of current track
    end timeout
    """

    /// Whether a cover's address is one of Spotify's own picture hosts.
    public static func artAllowed(_ address: String) -> Bool {
        guard NetRules.allowed(address), let host = URLComponents(string: address)?.host?.lowercased() else { return false }
        return host == "i.scdn.co" || host.hasSuffix(".scdn.co") || host.hasSuffix(".spotifycdn.com")
    }

    /// How long the three bars take until they are back where they began, in seconds.
    public static let barsRound = 3.6

    /// The three bars beside a song that plays (heights, 0.25 to 1) at a
    /// moment, in seconds; without one, as they stand when nothing may move.
    /// Each goes up and down a whole number of times a round, so it can repeat without a jump.
    public static func bars(at seconds: Double?) -> [Double] {
        guard let s = seconds else { return [0.55, 1, 0.75] }
        let turn = 2 * Double.pi * s / barsRound
        return [(3.0, 0.0), (4.0, 2.1), (2.0, 4.2)].map { 0.625 + 0.375 * sin($0.0 * turn + $0.1) }
    }
}
