// Fetches a track's synced lyrics from LRCLIB in the background (opt-in:
// `[music] lyrics = true`). Only the song's name, artist, album and length
// are sent. The Music tab (Phase 4) is what asks; the rules are in
// `Lyrics` (ConduCore).

import ConduCore
import Foundation

public final class LyricsSource {
    private let net: NetSource
    private let work: Work
    /// The last answers, by track: a song that comes round again is not asked for again.
    private var known: [TrackQuery: [LyricLine]] = [:]
    private var order: [TrackQuery] = []
    private static let most = 30

    public init(net: NetSource, work: Work) {
        self.net = net
        self.work = work
    }

    /// The timed lines of a track, on the main thread; empty when there are
    /// none, or on any error.
    public func fetch(_ query: TrackQuery, _ done: @escaping ([LyricLine]) -> Void) {
        if let have = known[query] {
            done(have)
            return
        }
        let net = self.net, work = self.work
        work.run { [weak self] in
            let lines = Lyrics.lookUp(query) { net.json($0) }
            work.main {
                self?.remember(query, lines)
                done(lines)
            }
        }
    }

    private func remember(_ query: TrackQuery, _ lines: [LyricLine]) {
        // What wasn't found is asked for again another time: the service may have been down.
        guard !lines.isEmpty else { return }
        if known[query] == nil { order.append(query) }
        known[query] = lines
        while order.count > LyricsSource.most { known[order.removeFirst()] = nil }
    }
}

public extension Services {
    var lyrics: LyricsSource { self.get("lyrics") { LyricsSource(net: self.net, work: self.work) } }
}
