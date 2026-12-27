// The Music tab: what plays in Music or Spotify, with its cover, a seek
// line, play, pause, next and previous, the player's own volume and, when
// switched on, the line of the lyrics being sung. While something plays the
// closed island shows it.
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
            // Three pixels for each of the 88 points it is drawn at: whole, 3000 × 3000 of them would take 36 MB.
            let image = given.flatMap { PictureTools.small($0, side: 264) }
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

    /// The time moves on twice a second while the tab is open and something plays; otherwise nothing ticks.
    private func pace() {
        let wanted = open && isLive
        if wanted, timer == nil {
            timer = Timer.main(0.5, repeats: true, tolerance: 0.1) { [weak self] _ in self?.host.redraw() }
        } else if !wanted, let t = timer {
            t.invalidate()
            timer = nil
        }
    }

    override func draw(_ p: Painter, _ r: Rect) {
        guard let t = shown else {
            drawNothing(p, r)
            return
        }
        let estimate = MusicLogic.position(t, nowMs: nowMs)
        let pos = MusicLogic.steady(lastShown: lastShown, estimate: estimate, playing: t.playing)
        lastShown = pos

        let (top, afterTop) = r.cutTop(88)
        let (art, rest) = top.cutLeft(88)
        drawArt(p, art, t)
        let (controls, titles) = rest.cutRight(min(156, rest.w * 0.42))
        drawTitles(p, titles.cutLeft(14).1.cutRight(12).1, t)
        drawControls(p, controls, t)

        let (seek, below) = afterTop.cutTop(12).1.cutTop(22)
        drawSeek(p, seek, t, pos)
        drawBelow(p, below.cutTop(8).1, t, pos)
    }

    private func drawArt(_ p: Painter, _ r: Rect, _ t: Track) {
        if let image = art(t) {
            p.image(image, in: r, radius: 16)
            if !t.playing { p.fill(r, RGBA(0, 0, 0, 0x5C), radius: 16) }
        } else {
            p.fill(r, p.veil(0.08), radius: 16)
            p.symbol("music.note", in: r, size: 30, color: p.subtext)
        }
    }

    /// Title, artist (in the accent colour), then the player and, while paused, a "Paused" label.
    private func drawTitles(_ p: Painter, _ r: Rect, _ t: Track) {
        let block = r.centred(w: r.w, h: 66)
        let (title, afterTitle) = block.cutTop(22)
        p.text(t.title.isEmpty ? tr("Unknown title") : t.title, in: title, size: 15.5, weight: .semibold)
        let (artist, chips) = afterTitle.cutTop(18)
        p.text(t.artist, in: artist, size: 12.5, color: p.accent)
        var x = chips.x
        let y = chips.y + 6
        for (label, on) in [(t.player.appName, false), (tr("Paused"), true)] where !on || !t.playing {
            let w = p.measure(label, size: 10, weight: .semibold).w + 14
            guard x + w <= chips.maxX else { break }
            let chip = Rect(x: x, y: y, w: w, h: 18)
            p.fill(chip, on ? p.accent.alpha(0.15) : p.veil(0.08), radius: 9)
            p.text(label, in: chip, size: 10, weight: .semibold, color: on ? p.accent : p.subtext, align: .centre)
            x += w + 5
        }
    }

    /// Previous, play or pause (a filled circle in the accent) and next; the player's own volume under them.
    private func drawControls(_ p: Painter, _ r: Rect, _ t: Track) {
        let cy = r.y + 34
        let play = Rect(x: r.maxX - 74 - 23, y: cy - 23, w: 46, h: 46)
        p.fill(play, p.accent, radius: 23)
        p.hit(play, Action("music.play"), radius: 23)
        p.symbol(t.playing ? "pause.fill" : "play.fill", in: play, size: 17, color: p.onAccent)
        p.iconButton("backward.fill", in: Rect(x: play.x - 46, y: cy - 19, w: 38, h: 38), Action("music.prev"), size: 14)
        p.iconButton("forward.fill", in: Rect(x: play.maxX + 8, y: cy - 19, w: 38, h: 38), Action("music.next"), size: 14)
        guard let volume = t.volume else { return }
        let row = Rect(x: play.x - 46, y: r.y + 64, w: 46 + 46 + 46, h: 20)
        let (icon, bar) = row.cutLeft(20)
        p.symbol(volume == 0 ? ["speaker.slash.fill"] : ["speaker.wave.2.fill", "speaker.fill"], in: icon, size: 10, color: p.subtext)
        p.slider(in: bar.cutLeft(4).1.cutRight(8).1, value: Double(volume) / 100, Action("music.volume"), color: p.subtext, knob: false)
    }

    /// The time that has passed, the line through the song, and what is left.
    private func drawSeek(_ p: Painter, _ r: Rect, _ t: Track, _ pos: Int) {
        let shownPos = dragging.map { Int($0 * Double(t.durationMs)) } ?? pos
        let (leftR, rest) = r.cutLeft(44)
        let (rightR, bar) = rest.cutRight(48)
        p.text(MusicLogic.timeText(shownPos), in: leftR, size: 10.5, color: p.subtext, digits: true)
        if t.durationMs > 0 {
            p.text("-" + MusicLogic.timeText(MusicLogic.leftMs(duration: t.durationMs, shown: shownPos)), in: rightR, size: 10.5, color: p.subtext,
                   align: .right, digits: true)
            p.slider(in: bar.inset(dx: 6, dy: 0), value: Double(shownPos) / Double(t.durationMs), Action("music.seek"))
        } else {
            p.progress(in: Rect(x: bar.x + 6, y: bar.midY - 3, w: bar.w - 12, h: 6), value: 0)
        }
    }

    /// Under the seek line: how to allow the player, or the lyrics.
    private func drawBelow(_ p: Painter, _ r: Rect, _ t: Track, _ pos: Int) {
        if waiting.contains(t.player) {
            let label = tr("Allow…")
            let w = p.measure(label, size: 11, weight: .medium).w + 26
            let (button, text) = r.cutRight(w)
            p.text(asking == t.player ? tr("Answer macOS' question…")
                    : trf("For the cover, the place in the song and the buttons, macOS asks whether Condu may control {}.", t.player.appName),
                   in: text.cutRight(10).1, size: 10.5, color: p.subtext, lines: 3, top: true)
            p.button(label, in: button.cutTop(26).0, Action("music.ask", t.player.rawValue), style: .accent, size: 11, enabled: asking == nil)
            return
        }
        if refused.contains(t.player) {
            let words = trf("Allow Condu to control {} in System Settings, Privacy & Security, Automation: for the cover, the place in the song and the buttons.",
                            t.player.appName)
            let (button, text) = r.cutRight(min(150, r.w * 0.34))
            p.text(words, in: text.cutRight(8).1, size: 10.5, color: Painter.orange, lines: 3, top: true)
            p.button(tr("Open System Settings…"), in: button.cutTop(26).0, Action("music.allow"), size: 10.5)
            return
        }
        guard host.config.music.lyrics, r.h >= 30 else { return }
        guard let lines = lines(t) else { return }
        guard !lines.isEmpty else {
            p.text(tr("No lyrics for this track"), in: r.cutTop(20).0, size: 11.5, color: p.subtext, align: .centre)
            return
        }
        let (now, next) = r.cutTop(22)
        if let i = Lyrics.currentLine(lines, at: pos) {
            p.text(lines[i].text.isEmpty ? "♪" : lines[i].text, in: now, size: 13.5, weight: .semibold, align: .centre)
            if i + 1 < lines.count { p.text(lines[i + 1].text, in: next.cutTop(18).0, size: 11.5, color: p.subtext, align: .centre) }
        } else if let first = lines.first {
            p.text("♪", in: now, size: 13.5, weight: .semibold, color: p.subtext, align: .centre)
            p.text(first.text, in: next.cutTop(18).0, size: 11.5, color: p.subtext, align: .centre)
        }
    }

    private func drawNothing(_ p: Painter, _ r: Rect) {
        if let player = MusicPlayer.allCases.first(where: { waiting.contains($0) }) {
            p.ask("music.note", trf("Show what {} plays?", player.appName),
                  asking == nil ? tr("macOS asks you once whether Condu may control it.") : tr("Answer macOS' question…"),
                  button: tr("Allow…"), Action("music.ask", player.rawValue), enabled: asking == nil, in: r)
            return
        }
        if let player = MusicPlayer.allCases.first(where: { refused.contains($0) }) {
            p.ask("lock", trf("Condu may not ask {} what plays", player.appName),
                  tr("Allow it in System Settings, Privacy & Security, Automation."),
                  button: tr("Open System Settings…"), Action("music.allow"), in: r)
            return
        }
        p.empty("music.note", tr("Nothing playing"), tr("Start something in Music or Spotify and it shows up here"), in: r)
    }

    // MARK: What happens

    private func send(_ command: MusicCommand) {
        guard let t = shown else { return }
        // Pressing a button is as good as pressing "Allow…": it is done when the user has said yes.
        if source.permission(t.player) == .unasked {
            allow(t.player) { [weak self] in self?.send(command) }
            return
        }
        guard source.send(command, to: t.player) else {
            // Not taken: asked again, which also tells whether Condu is allowed at all.
            refresh(t.player)
            changed()
            return
        }
        news[t.player, default: 0] += 1
        tracks[t.player] = MusicLogic.after(command, t, nowMs: nowMs)
        lastShown = nil
        changed()
        if command == .next || command == .previous { expectChange(t.player, from: t.key) }
    }

    override func act(_ action: Action) {
        switch action.id {
        case "music.play": send(.playPause)
        case "music.next": send(.next)
        case "music.prev": send(.previous)
        case "music.ask":
            if let player = MusicPlayer(rawValue: action.arg) { allow(player) }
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
                                  "cover": shown.flatMap(art) != nil, "ticking": timer != nil]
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
