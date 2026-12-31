// The Music tab: what plays in Music or Spotify, with its cover, play,
// pause, next and previous, the player's own volume and, when switched on,
// the line of the lyrics being sung. The island's edge is the seek line.
// While something plays the closed island shows it.
//
// What a player's notices say (name, artist, album) needs nothing. The
// cover, the exact place in the song and the buttons need macOS' Automation
// permission for that player. Whether it is there is looked up before every
// time, without macOS asking; its question comes only when the user presses
// "Allow…" or one of the player's buttons. (Opening the tab is not enough:
// the island opens on the tab used last, so resting the pointer on it would
// be. Nor does Condu remember who was allowed: macOS forgets it when Condu
// is rebuilt.)

import AppKit
import ConduCore

final class MusicPanel: Panel {
    private var tracks: [MusicPlayer: Track] = [:]
    /// The user said no to Condu talking to this player.
    private var refused: Set<MusicPlayer> = []
    /// Nobody was asked yet about this one.
    private var waiting: Set<MusicPlayer> = []
    /// macOS' question about this one is on the screen.
    private var asking: MusicPlayer?
    /// The players whose answer is on its way.
    private var asked: Set<MusicPlayer> = []
    /// How often each player was heard from or told something: an answer to a question from before that is out of date.
    private var news: [MusicPlayer: Int] = [:]
    /// A player that was told to go to another song, the song it had then, and the timer that looks.
    private var expected: (player: MusicPlayer, key: String, timer: Timer)?
    /// The song whose cover was asked for last, and the picture once it is there.
    private(set) var cover: (key: String, image: NSImage?)?
    /// The last cover that came from an address: the songs of one album share it.
    private var fetched: (address: String, image: NSImage)?
    /// A cover was left out because nothing showed it.
    private var leftOut = false
    /// The song whose lyrics were asked for last, and its lines once the answer is there. (`LyricsSource` remembers more.)
    private var lyrics: (key: String, lines: [LyricLine]?)?
    /// What was shown when it was last looked at (`changed`).
    private var before: Track?
    private var lastShown: Int?
    private var dragging: Double?
    private var open = false
    private var timer: Timer?
    private var source: MusicSource { host.services.music }

    init(host: PanelHost) {
        super.init(id: .music, host: host)
    }

    private var shown: Track? { MusicLogic.pick(Array(tracks.values), preferred: host.config.music.player) }
    private func art(_ t: Track) -> NSImage? { cover?.key == t.key ? cover?.image : nil }
    private func lines(_ t: Track) -> [LyricLine]? { lyrics?.key == t.key ? lyrics?.lines : nil }

    // MARK: Listening, with the island closed too

    override func start() {
        // An earlier Condu remembered here which players had answered.
        try? host.gate.remove(host.gate.dataDir.appendingPathComponent("music.json"))
        source.watch { [weak self] player, info in self?.heard(player, info) }
        // A song that plays already is in no notice until it changes. (Once Condu has started: the look takes a moment.)
        host.services.work.main { [weak self] in MusicPlayer.allCases.forEach { self?.refresh($0) } }
    }

    override func stop() {
        source.unwatch()
        expected?.timer.invalidate()
        expected = nil
        timer?.invalidate()
        timer = nil
    }

    private func heard(_ player: MusicPlayer, _ info: [String: Any]) {
        news[player, default: 0] += 1
        if let t = MusicLogic.read(notice: info, from: player, nowMs: nowMs) {
            let old = tracks[player]
            tracks[player] = MusicLogic.merged(t, over: old, nowMs: nowMs)
            // Another song: its cover and its exact place are the player's to tell.
            if old?.key != t.key { refresh(player, after: old?.key ?? "") }
        } else {
            tracks[player] = nil
            // Quit: there is nothing to allow any more.
            if !source.running(player) {
                waiting.remove(player)
                refused.remove(player)
            }
        }
        changed()
    }

    /// Another song is on its way: looks for it a few times, half a second
    /// apart, so it shows even when the player's notice doesn't come.
    private func expectChange(_ player: MusicPlayer, from key: String) {
        expected?.timer.invalidate()
        var looks = 0
        let t = Timer.main(0.5, repeats: true, tolerance: 0.1) { [weak self] timer in
            looks += 1
            // (The fifth time only ends it: the answer to the fourth takes a moment.)
            if looks > 4 || self?.lookForChange() != false {
                timer.invalidate()
                self?.expected = nil
            }
        }
        expected = (player, key, t)
    }

    /// Asks the player once more; true when nothing more is to be expected. (Internal, for the tests.)
    @discardableResult
    func lookForChange() -> Bool {
        guard let e = expected, source.running(e.player), source.permission(e.player) == .allowed else { return true }
        let then = news[e.player]
        source.ask(e.player) { [weak self] answer in
            guard let self = self, then == self.news[e.player], case .track(let t) = answer, t.key != e.key else { return }
            self.keep(t)
            self.expected?.timer.invalidate()
            self.expected = nil
            self.changed()
        }
        return expected == nil
    }

    /// What follows from another song or another player, or from playing starting or stopping.
    private func changed() {
        let was = before
        before = shown
        if shown?.key != was?.key {
            lastShown = nil
            dragging = nil
            if cover?.key != shown?.key { cover = nil }
        }
        wantLyrics()
        if isLive != (was?.playing == true) { host.liveChanged() }
        pace()
        host.redraw()
        // The other player's song shows now and its cover wasn't asked for. (A player on its way to another
        // song would still hand out the old cover: there `lookForChange` asks.)
        if let t = shown, t.player != was?.player, cover?.key != t.key, expected?.player != t.player, !asked.contains(t.player) {
            refresh(t.player)
        }
    }

    /// Asks a player itself, if it may be asked: its place in the song, its volume, the cover. The answer comes
    /// later; what is known of it stays until then, and when there is none. `gone` is the song that has just
    /// given way to another ("" for none), when that is why it is asked.
    private func refresh(_ player: MusicPlayer, after gone: String? = nil) {
        refused.remove(player)
        waiting.remove(player)
        guard source.running(player) else {
            tracks[player] = nil
            return
        }
        switch source.permission(player) {
        case .allowed: break
        case .unasked:
            waiting.insert(player)
            return
        case .refused:
            refused.insert(player)
            return
        // (It is just starting: its own notice comes when something plays.)
        case .unknown: return
        }
        let key = tracks[player]?.key, then = news[player]
        asked.insert(player)
        source.ask(player) { [weak self] answer in
            guard let self = self else { return }
            self.asked.remove(player)
            guard then == self.news[player] else {
                // Overtaken by a notice or a button: asked anew. (Another song was asked about when it was named.)
                if self.tracks[player]?.key == key { self.refresh(player, after: gone) }
                return
            }
            switch answer {
            case .track(let t) where t.key != gone: self.keep(t)
            // Asked this early a player may not answer, or still name the song before: the notice knows better.
            case .track, .noAnswer: if let gone = gone { self.expectChange(player, from: gone) }
            case .nothing, .notRunning: self.tracks[player] = nil
            case .notAllowed: self.refused.insert(player)
            }
            self.changed()
        }
    }

    /// What a player said when it was asked: that isn't hearing from it, so it doesn't change which one shows.
    private func keep(_ track: Track) {
        var t = track
        t.heardAtMs = tracks[t.player]?.heardAtMs ?? 0
        tracks[t.player] = t
        fetchCover(t)
    }

    /// The user's click: macOS may ask now. Its window waits for the answer, so in the background.
    private func allow(_ player: MusicPlayer, _ then: @escaping () -> Void = {}) {
        guard asking == nil else { return }
        asking = player
        let source = self.source, work = host.services.work
        work.run { [weak self] in
            let answer = source.request(player)
            work.main {
                guard let self = self else { return }
                self.asking = nil
                self.refresh(player)
                self.changed()
                if answer == .allowed { then() }
            }
        }
        host.redraw()
    }

    /// Only for a song its player has just named: a moment after a change it still hands out the old cover.
    private func fetchCover(_ t: Track) {
        guard t.key == shown?.key, art(t) == nil else { return }
        // The thin line shows no cover; the tab asks when it opens.
        leftOut = !open && host.config.island.musicLine
        guard !leftOut else { return }
        let key = t.key, address = t.artAddress, handedOver = t.player == .music
        if let f = fetched, f.address == address {
            cover = (key, f.image)
            return
        }
        cover = (key, nil)
        guard handedOver || MusicLogic.artAllowed(address) else { return }
        let source = self.source, net = host.services.net, work = host.services.work
        work.run { [weak self] in
            // Music hands over the picture itself; Spotify says where it is.
            let given = handedOver ? source.cover() : net.bytes(address, most: 3 * 1024 * 1024)
            // Two pixels for each of the 262 points it is drawn at: whole, 3000 × 3000 of them would take 36 MB.
            let image = given.flatMap { PictureTools.small($0, side: 524) }
            work.main {
                guard let self = self, let image = image, self.shown?.key == key else { return }
                let picture = NSImage(cgImage: image, size: .zero)
                self.cover = (key, picture)
                if !handedOver { self.fetched = (address, picture) }
                self.host.redraw()
            }
        }
    }

    private func wantLyrics() {
        guard open, host.config.music.lyrics, let t = shown, !t.title.isEmpty, lyrics?.key != t.key else { return }
        let key = t.key
        lyrics = (key, nil)
        host.services.lyrics.fetch(t.query) { [weak self] lines in
            guard let self = self, self.lyrics?.key == key else { return }
            self.lyrics = (key, lines)
            if self.open { self.host.redraw() }
        }
    }

    /// Another player may have been chosen, or the lyrics switched on.
    override func configChanged() {
        changed()
        // The closed island shows the cover again.
        if leftOut, !host.config.island.musicLine, let t = shown {
            leftOut = false
            refresh(t.player)
        }
    }

    // MARK: The closed island

    override var isLive: Bool { shown?.playing == true }

    override func drawClosed(_ p: Painter, _ layout: IslandLayout) -> Bool {
        guard let t = shown, t.playing else { return false }
        if t.durationMs > 0, !mute(t) { p.edge(Double(MusicLogic.position(t, nowMs: nowMs)) / Double(t.durationMs)) }
        guard !layout.onlyEdge else { return true }
        func drawArt(_ r: Rect) {
            let side = min(r.w, r.h) - 8
            let spot = r.centred(w: side, h: side)
            if let image = art(t) { p.image(image, in: spot, radius: side * 0.24) } else {
                p.symbol("music.note", in: spot, size: side * 0.62, color: p.accent)
            }
        }
        guard host.config.island.musicTitle else {
            drawArt(layout.leftEar)
            p.rhythm(in: layout.rightEar)
            return true
        }
        // The island is wider for the words (`SizeClass.music`): the cover and the bars go to its ends.
        if layout.rightEar.x > layout.leftEar.maxX + 1 {
            // A notch between them: the title on one side, who sings it on the other.
            let (art, title) = layout.leftEar.cutLeft(Placement.notchEar)
            let (barsR, artist) = layout.rightEar.cutRight(Placement.notchEar)
            drawArt(art)
            p.rhythm(in: barsR)
            p.text(t.title, in: title.inset(dx: 3, dy: 0), size: 11.5, weight: .medium)
            p.text(t.artist, in: artist.inset(dx: 3, dy: 0), size: 11.5, weight: .medium, color: p.subtext, align: .right)
        } else {
            let body = layout.body.inset(dx: 8, dy: 0)
            let (art, rest) = body.cutLeft(body.h)
            let (barsR, words) = rest.cutRight(26)
            drawArt(art)
            p.rhythm(in: barsR)
            p.text(t.artist.isEmpty ? t.title : "\(t.title) · \(t.artist)", in: words.inset(dx: 4, dy: 0), size: 11.5, weight: .medium)
        }
        return true
    }

    // MARK: The tab

    override func opened() {
        open = true
        let work = host.services.work
        let ask = { [weak self] in
            guard let self = self, self.open else { return }
            for player in MusicPlayer.allCases { self.refresh(player) }
            // No lyrics came: the service may have been down, so it is asked again.
            if self.lyrics?.lines?.isEmpty == true { self.lyrics = nil }
            self.changed()
        }
        // Looking up the permission takes some 10 ms a player: with a song to show meanwhile, not while the island still opens.
        guard shown != nil else { return work.main(ask) }
        work.run {
            work.pause(0.4)
            work.main(ask)
        }
    }

    override func closed() {
        open = false
        dragging = nil
        pace()
    }

    override func viewChanged() { pace() }

    /// While something plays the time moves on twice a second in the open tab, and every three seconds (a long
    /// recording's more seldom), a point or two, on the closed island's edge. The thin line shows nothing, and there is
    /// no edge without the song's length or its player's permission. Otherwise nothing ticks.
    private func pace() {
        let edge = shown.map { t in host.config.island.musicLine || mute(t) ? 0 : t.durationMs > 0 ? max(3, Double(t.durationMs) / 300_000) : 0 } ?? 0
        let every = !isLive || !host.onView ? 0 : open ? 0.5 : edge
        guard timer?.timeInterval ?? 0 != every else { return }
        timer?.invalidate()
        timer = every == 0 ? nil : Timer.main(every, repeats: true, tolerance: every / 5) { [weak self] _ in self?.host.redraw() }
    }

    override func draw(_ p: Painter, _ r: Rect) {
        guard let t = shown else {
            drawNothing(p, r)
            return
        }
        let estimate = MusicLogic.position(t, nowMs: nowMs)
        let pos = MusicLogic.steady(lastShown: lastShown, estimate: estimate, playing: t.playing)
        lastShown = pos

        let side = Rect(x: r.x + indent(t, r), y: r.y, w: r.w - indent(t, r), h: r.h)
        var room = side
        if !mute(t) {
            let (times, upper) = side.cutBottom(18)
            drawTimes(p, times, t, pos)
            room = upper.cutBottom(4).1
        }
        let (controls, words) = room.cutBottom(44)
        drawControls(p, controls, t)
        drawBelow(p, drawTitles(p, words, t), t, pos)
    }

    /// The player doesn't let itself be asked: there is no cover, and nobody knows the place in the song.
    private func mute(_ t: Track) -> Bool { waiting.contains(t.player) || refused.contains(t.player) }

    /// How far in the words begin: past the cover, when there is one to be had.
    private func indent(_ t: Track, _ r: Rect) -> Double { mute(t) ? 0 : min(264, r.w * 0.44) }

    /// The cover fills the island's left, out to its edges, and fades into its colour before the words begin.
    override func ground(_ p: Painter, _ ground: Rect, body: Rect) {
        guard let t = shown, !mute(t) else { return }
        let r = Rect(x: ground.x, y: ground.y, w: body.x - ground.x + indent(t, body) - 16, h: ground.h)
        if let image = art(t) {
            p.fading(image, in: r, from: 0.62, strength: t.playing ? 1 : 0.42)
        } else {
            p.symbol("music.note", in: r, size: 64, color: p.veil(0.22))
        }
    }

    /// The title as large as it fits, and who sings it; gives back the room below them.
    private func drawTitles(_ p: Painter, _ r: Rect, _ t: Track) -> Rect {
        let title = t.title.isEmpty ? tr("Unknown title") : t.title
        let large = p.measure(title, size: 30, weight: .heavy, round: true).w <= r.w
        let (titleR, rest) = r.cutTop(large ? 36 : 48)
        p.text(title, in: titleR, size: large ? 30 : 19, weight: .heavy, lines: large ? 1 : 2, round: true)
        let (artist, below) = rest.cutTop(20)
        p.text(t.artist, in: artist, size: 15, weight: .medium, color: p.accent)
        return below
    }

    /// Previous, play or pause and next; the player's own volume at the end of their row.
    private func drawControls(_ p: Painter, _ r: Rect, _ t: Track) {
        let prev = Rect(x: r.x - 9, y: r.midY - 18, w: 36, h: 36), play = Rect(x: prev.maxX + 6, y: r.midY - 22, w: 44, h: 44)
        let next = Rect(x: play.maxX + 6, y: prev.y, w: 36, h: 36)
        p.iconButton("backward.fill", in: prev, Action("music.prev"), size: 16)
        p.iconButton(t.playing ? "pause.fill" : "play.fill", in: play, Action("music.play"), size: 26, color: p.accent)
        p.iconButton("forward.fill", in: next, Action("music.next"), size: 16)
        guard let volume = t.volume else { return }
        let w = min(118, r.maxX - next.maxX - 12)
        let (icon, bar) = Rect(x: r.maxX - w, y: r.midY - 10, w: w, h: 20).cutLeft(18)
        p.symbol(volume == 0 ? ["speaker.slash.fill"] : ["speaker.wave.2.fill", "speaker.fill"], in: icon, size: 11, color: p.subtext)
        p.slider(in: bar.cutLeft(6).1, value: Double(volume) / 100, Action("music.volume"), color: p.subtext, knob: false)
    }

    /// The time that has passed, the player, and what is left, right above the island's edge, which shows how far that is.
    private func drawTimes(_ p: Painter, _ r: Rect, _ t: Track, _ pos: Int) {
        let shownPos = dragging.map { Int($0 * Double(t.durationMs)) } ?? pos
        let (leftR, rest) = r.cutLeft(52)
        let (rightR, middle) = rest.cutRight(52)
        p.text(MusicLogic.timeText(shownPos), in: leftR, size: 11.5, weight: .semibold, color: p.subtext, digits: true)
        p.text(t.playing ? t.player.appName : tr("Paused"), in: middle, size: 11.5, weight: .medium, color: p.subtext, align: .centre)
        guard t.durationMs > 0 else { return }
        p.text("-" + MusicLogic.timeText(MusicLogic.leftMs(duration: t.durationMs, shown: shownPos)), in: rightR, size: 11.5, weight: .semibold,
               color: p.subtext, align: .right, digits: true)
        p.edge(Double(shownPos) / Double(t.durationMs), Action("music.seek"))
    }

    /// Under the titles: how to allow the player, or the lyrics; paused, the album.
    private func drawBelow(_ p: Painter, _ r: Rect, _ t: Track, _ pos: Int) {
        if mute(t) {
            let asks = waiting.contains(t.player), label = asks ? tr("Allow…") : tr("Open System Settings…")
            let words = !asks
                ? trf("Allow Condu to control {} in System Settings, Privacy & Security, Automation: for the cover, the place in the song and the buttons.",
                      t.player.appName)
                : asking == t.player ? tr("Answer macOS' question…")
                : trf("For the cover, the place in the song and the buttons, macOS asks whether Condu may control {}.", t.player.appName)
            let room = r.cutTop(8).1, lines = max(1, Int((room.h - 34) / Painter.lineHeight(12)))
            let h = min(room.h - 34, p.measure(words, size: 12, width: room.w, lines: lines).h)
            p.text(words, in: Rect(x: room.x, y: room.y, w: room.w, h: h), size: 12, color: asks ? p.subtext : Painter.orange, lines: lines, top: true)
            p.button(label, in: Rect(x: room.x, y: room.y + h + 6, w: min(room.w, p.measure(label, size: 12, weight: .medium).w + 28), h: 26),
                     asks ? Action("music.ask", t.player.rawValue) : Action("music.allow"), style: asks ? .accent : .soft, size: 12,
                     enabled: asking == nil)
            return
        }
        let room = r.cutTop(12).1
        let paused = t.playing ? "" : t.album
        guard host.config.music.lyrics, let lines = lines(t), !(lines.isEmpty && !paused.isEmpty) else {
            p.text(paused, in: room.cutTop(18).0, size: 13, color: p.subtext)
            return
        }
        guard !lines.isEmpty else {
            p.text(tr("No lyrics for this track"), in: room.cutTop(18).0, size: 13, color: p.subtext)
            return
        }
        let i = Lyrics.currentLine(lines, at: pos)
        let now = i.map { lines[$0].text.isEmpty ? "♪" : lines[$0].text } ?? "♪"
        let two = p.measure(now, size: 15, weight: .semibold).w > room.w
        let (nowR, nextR) = room.cutTop(two ? 38 : 20)
        p.text(now, in: nowR, size: 15, weight: .semibold, color: i == nil ? p.subtext : nil, lines: two ? 2 : 1, top: true)
        let next = (i ?? -1) + 1
        if next < lines.count { p.text(lines[next].text, in: nextR.cutTop(20).0, size: 13, color: p.subtext) }
    }

    private func drawNothing(_ p: Painter, _ r: Rect) {
        if let player = MusicPlayer.allCases.first(where: { waiting.contains($0) }) {
            p.quiet(trf("Show what {} plays?", player.appName),
                    asking == nil ? tr("macOS asks you once whether Condu may control it.") : tr("Answer macOS' question…"),
                    asking == nil ? [(tr("Allow…"), Action("music.ask", player.rawValue))] : [], style: .accent, in: r)
            return
        }
        if let player = MusicPlayer.allCases.first(where: { refused.contains($0) }) {
            p.quiet(trf("Condu may not ask {} what plays", player.appName),
                    tr("Allow it in System Settings, Privacy & Security, Automation."),
                    [(tr("Open System Settings…"), Action("music.allow"))], style: .accent, in: r)
            return
        }
        p.quiet(tr("Nothing playing"), tr("Start something in Music or Spotify and it shows up here"),
                MusicPlayer.allCases.filter { source.app($0) != nil }.map { (trf("Open {}", $0.appName), Action("music.open", $0.rawValue)) }, in: r)
    }

    // MARK: What happens

    private func send(_ command: MusicCommand) {
        guard let t = shown else { return }
        // Pressing a button is as good as pressing "Allow…": it is done when the user has said yes.
        if source.permission(t.player) == .unasked {
            allow(t.player) { [weak self] in self?.send(command) }
            return
        }
        // Shown as done at once: the player's answer takes a moment, and is nearly always yes.
        news[t.player, default: 0] += 1
        let then = news[t.player]
        tracks[t.player] = MusicLogic.after(command, t, nowMs: nowMs)
        lastShown = nil
        changed()
        source.send(command, to: t.player) { [weak self] taken in
            guard let self = self else { return }
            guard taken else {
                // Not taken: as it was, and asked again, which also tells whether Condu is allowed at all.
                if then == self.news[t.player] { self.tracks[t.player] = t }
                self.refresh(t.player)
                self.changed()
                return
            }
            if command == .next || command == .previous { self.expectChange(t.player, from: t.key) }
        }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "music.play": send(.playPause)
        case "music.next": send(.next)
        case "music.prev": send(.previous)
        case "music.ask":
            if let player = MusicPlayer(rawValue: action.arg) { allow(player) }
        case "music.open":
            if let url = MusicPlayer(rawValue: action.arg).flatMap(source.app) { host.open(url) }
        case "music.allow":
            if let url = URL(string: SystemSettings.Page.automation.rawValue) { host.open(url) }
        default: break
        }
    }

    /// The seek line and the volume are dragged: the song moves when the line is let go.
    override func press(_ press: Press) {
        switch press.action.id {
        case "music.seek":
            guard let t = shown, t.durationMs > 0 else { return }
            if press.phase == .up {
                dragging = nil
                send(.seek(press.fraction * Double(t.durationMs) / 1000))
            } else {
                dragging = press.fraction
                host.redraw()
            }
        case "music.volume":
            if press.phase == .up { send(.volume(Int((press.fraction * 100).rounded()))) }
        default:
            super.press(press)
        }
    }

    override func debugState() -> [String: Any] {
        var out: [String: Any] = ["playing": isLive, "players": tracks.count, "refused": refused.count, "waiting": waiting.count,
                                  "cover": shown.flatMap(art) != nil, "every": timer?.timeInterval ?? 0]
        if let t = shown {
            out["player"] = t.player.rawValue
            out["title"] = t.title
            out["positionMs"] = MusicLogic.position(t, nowMs: nowMs)
            out["durationMs"] = t.durationMs
            if let v = t.volume { out["volume"] = v }
            if let lines = lines(t) {
                out["lyrics"] = lines.count
                if let i = Lyrics.currentLine(lines, at: MusicLogic.position(t, nowMs: nowMs)) { out["line"] = i }
            }
        }
        return out
    }
}
