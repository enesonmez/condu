// The weather tile of the Widgets tab. Nothing is asked of the internet
// until the user has typed a place, or its position in Settings; then
// Open-Meteo is asked for that place when the tab is opened, at most every half
// hour. The place's name and position are all that is sent.

import AppKit
import ConduCore

final class WeatherTile {
    private unowned let host: PanelHost
    private(set) var report: WeatherReport?
    private var trouble: WeatherTrouble?
    /// When the weather was last asked for (ms), and whether an answer is due.
    private var asked: Int?
    private var waiting = false
    private var editing = false
    private var draft = ""
    /// The place from the settings, as typed.
    private var place = ""
    private var position: (latitude: Double, longitude: Double)?
    /// Where the place is, once found: it is looked up once, not every half hour.
    private var found: WeatherPlace?
    /// The Widgets tab is on view: only then is anything asked.
    private var open = false

    init(host: PanelHost) {
        self.host = host
    }

    /// By the clock that goes on while the Mac sleeps.
    private var nowMs: Int { DateText.nowMs }

    /// Follows the settings; another place makes the old report worthless.
    private func follow() {
        let w = host.config.widgets
        let typed = w.place.trimmingCharacters(in: .whitespaces)
        var at: (latitude: Double, longitude: Double)?
        if let lat = w.latitude, let lon = w.longitude { at = (lat, lon) }
        guard typed != place || at?.latitude != position?.latitude || at?.longitude != position?.longitude else { return }
        place = typed
        position = at
        // Without a name it is called by what is asked for.
        found = at.map { a in
            let name = typed.isEmpty ? String(format: "%.2f, %.2f", a.latitude, a.longitude) : typed
            return WeatherPlace(name: name, country: "", latitude: a.latitude, longitude: a.longitude)
        }
        report = nil
        trouble = nil
        asked = nil
    }

    private func ask() {
        guard !place.isEmpty || position != nil, !waiting, Weather.stale(asked: asked, failed: trouble != nil, now: nowMs) else { return }
        // Another day has begun: the old report's "now" and "today" are over, whether or not an answer comes.
        if let last = asked, WallClock.today(Date(timeIntervalSince1970: Double(last) / 1000)) != WallClock.today() { report = nil }
        asked = nowMs
        waiting = true
        let (place, known) = (self.place, self.found)
        let net = host.services.net, work = host.services.work
        work.run { [weak self] in
            let spot = known.map(Result.success) ?? Weather.find(place, json: { net.json($0) })
            let answer = spot.flatMap { Weather.report(at: $0, json: { net.json($0) }) }
            work.main {
                guard let self = self else { return }
                self.waiting = false
                // Another place meanwhile: this answer is not wanted any more, the new place's is.
                guard self.place == place, self.found == known else {
                    if self.open { self.ask() }
                    self.host.redraw()
                    return
                }
                self.found = try? spot.get()
                switch answer {
                case .success(let r):
                    self.report = r
                    self.trouble = nil
                case .failure(let t): self.trouble = t
                }
                self.host.redraw()
            }
        }
    }

    func start() { follow() }

    func opened() {
        open = true
        follow()
        editing = false
        ask()
    }

    func closed() {
        open = false
        editing = false
    }

    func configChanged() {
        follow()
        if open { ask() }
    }

    /// The island stays open though the pointer has left: the field has the keyboard.
    var holdsOpen: Bool { editing }

    // MARK: Drawing

    func draw(_ p: Painter, _ r: Rect) {
        if let w = report, !editing { drawReport(p, r, w) } else { drawAsk(p, r) }
    }

    private func drawReport(_ p: Painter, _ r: Rect, _ w: WeatherReport) {
        let f = Weather.fahrenheit(host.config.widgets.unit, country: w.country)
        let wide = r.w >= 180
        // A click on the temperature switches between °C and °F.
        let temp = Weather.degrees(w.now, fahrenheit: f), number = Rect(x: r.x, y: r.y + 4, w: r.w - 60, h: 48)
        p.hit(number, Action("weather.unit"), hover: false)
        let high = p.figure(temp, in: number, size: 68)
        let beside = min(r.w - 50, p.measure(temp, size: 68, weight: .heavy, round: true).w + 12)
        SkyPicture.draw(p, Rect(x: r.x + beside, y: number.y + high / 2 - 25, w: 50, h: 50), w.sky, day: w.isDay)

        let (placeR, below) = r.cutTop(4 + max(high, 40) + 8).1.cutTop(20)
        let nameW = min(placeR.w - 28, p.measure(w.place, size: 15, weight: .semibold).w + 1)
        p.text(w.place, in: placeR.cutLeft(nameW).0, size: 15, weight: .semibold)
        let edit = Rect(x: placeR.x + nameW + 6, y: placeR.y - 1, w: 22, h: 22)
        p.hit(placeR.cutLeft(nameW).0, Action("weather.edit"), hover: false)
        p.fill(edit, p.veil(0.12), radius: 11)
        p.iconButton("pencil", in: edit, Action("weather.edit"), size: 12)

        let words = trf("{}, feels like {}", tr(w.words), Weather.degrees(w.feels, fahrenheit: f)), size = wide ? 12 : 11.0
        let (wordsR, afterWords) = below.cutTop(p.measure(words, size: size, width: r.w, lines: 2).h)
        p.text(words, in: wordsR, size: size, color: p.subtext, lines: 2, top: true)
        if let t = w.days.first {
            p.text(trf("Today {} to {}", Weather.degrees(t.low, fahrenheit: f), Weather.degrees(t.high, fahrenheit: f)), in: afterWords.cutTop(16).0,
                   size: size, color: p.subtext, digits: true)
        }
        let cells = r.cutBottom(58).0.columns(Weather.days, gap: 2)
        for (d, cell) in zip(w.days.dropFirst().prefix(Weather.days), cells) {
            let (dayName, rest) = cell.cutTop(15)
            p.text(DateText.weekdayShort(d.day.weekday), in: dayName, size: 11, weight: .semibold, color: p.subtext, align: .centre)
            let (picture, span) = rest.cutTop(28)
            SkyPicture.draw(p, picture.centred(w: 24, h: 24), d.sky, day: true)
            p.text("\(Weather.degrees(d.low, fahrenheit: f)) – \(Weather.degrees(d.high, fahrenheit: f))", in: span, size: wide ? 11 : 10,
                   weight: .semibold, align: .centre, digits: true)
        }
    }

    /// No weather yet: ask for a place, or say what is going on.
    private func drawAsk(_ p: Painter, _ r: Rect) {
        let loading = waiting && !editing
        let note: String
        if loading { note = tr("Looking outside…") } else if editing { note = tr("Press Enter to save") } else {
            switch trouble {
            case .noSuchPlace?: note = tr("No place by that name")
            case .offline?: note = tr("The weather service didn't answer")
            case nil: note = tr("Type your town to see it here")
            }
        }
        let known = !place.isEmpty && !editing && trouble != .noSuchPlace
        let below = r.cutTop(p.headline(known ? tr("Weather") : tr("Where are you?"), in: r, size: 26) + 3).1
        let (noteR, afterNote) = below.cutTop(p.measure(note, size: 12, width: r.w, lines: 3).h)
        p.text(note, in: noteR, size: 12, color: trouble != nil && !loading && !editing ? Painter.orange : p.subtext, lines: 3, top: true)
        if loading { return }
        let pill = afterNote.cutTop(12).1.cutTop(32).0
        p.fill(pill, p.veil(editing ? 0.16 : 0.09), radius: 16)
        if editing {
            p.field("weather.place", in: pill.inset(dx: 13, dy: 7), text: draft, placeholder: place.isEmpty ? tr("Town or city") : place, size: 13)
        } else {
            p.hit(pill, Action("weather.edit"), radius: 16)
            p.text(place.isEmpty ? tr("Town or city") : place, in: pill.inset(dx: 13, dy: 0), size: 13, color: p.subtext)
        }
    }

    // MARK: What happens

    func act(_ action: Action) {
        switch action.id {
        case "weather.edit":
            if !editing {
                editing = true
                draft = ""
            }
            host.focus("weather.place")
        case "weather.unit":
            let to: TempUnit = Weather.fahrenheit(host.config.widgets.unit, country: report?.country ?? "") ? .celsius : .fahrenheit
            host.setConfig(table: "widgets", key: "unit", value: ConfigEdit.literal(to.rawValue))
        default: break
        }
    }

    func fieldChanged(_ id: String, _ text: String) {
        if id == "weather.place" { draft = text }
    }

    func fieldCommitted(_ id: String, _ text: String) {
        guard id == "weather.place" else { return }
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        editing = false
        draft = ""
        guard !typed.isEmpty, typed.count <= 80 else { return }
        // A position in the settings goes before the name: it is the old place's. Nothing is asked between the three.
        let was = waiting
        waiting = true
        for key in position == nil ? [] : ["latitude", "longitude"] {
            host.setConfig(table: "widgets", key: key, value: ConfigEdit.literal(""))
        }
        host.setConfig(table: "widgets", key: "place", value: ConfigEdit.literal(typed))
        waiting = was
        follow()
        ask()
    }

    func key(_ key: Key) -> Bool {
        guard editing, key == .escape else { return false }
        editing = false
        draft = ""
        return true
    }

    func debugState() -> [String: Any] {
        var out: [String: Any] = ["place": !place.isEmpty, "report": report != nil, "waiting": waiting, "editing": editing]
        if let t = trouble { out["trouble"] = t == .offline ? "offline" : "noSuchPlace" }
        if let r = report {
            out["now"] = Weather.degreesUnit(r.now, fahrenheit: Weather.fahrenheit(host.config.widgets.unit, country: r.country))
            out["days"] = r.days.count
            out["sky"] = r.sky.rawValue
        }
        return out
    }

    /// A report as if fetched, for pictures and tests.
    func pretend(_ r: WeatherReport?, place: String, trouble: WeatherTrouble? = nil, waiting: Bool = false) {
        self.place = place
        report = r
        self.trouble = trouble
        self.waiting = waiting
        asked = nowMs
    }
}

/// Small weather pictures, drawn from shapes so they stay sharp at any size.
enum SkyPicture {
    private static let sun = RGBA(0xFF, 0xC8, 0x3D)
    private static let moon = RGBA(0xD9, 0xE2, 0xFF)
    private static let drop = RGBA(0x5A, 0xB2, 0xFF)
    private static let flake = RGBA(0xBF, 0xE3, 0xFF)
    private static let rays = 8

    /// Places points and lengths of a 24×24 drawing in a square on screen.
    private struct Pen {
        let p: Painter
        let x: Double, y: Double, s: Double
        /// Clouds are light on a dark island and darker on a light one.
        let cloud: RGBA, darkCloud: RGBA, night: RGBA

        func at(_ px: Double, _ py: Double) -> (x: Double, y: Double) { (x + px * s, y + py * s) }

        func circle(_ px: Double, _ py: Double, _ r: Double, _ c: RGBA) {
            let a = at(px, py)
            p.circle(a.x, a.y, r * s, c)
        }

        func line(_ from: (Double, Double), _ to: (Double, Double), _ w: Double, _ c: RGBA) {
            let a = at(from.0, from.1), b = at(to.0, to.1)
            p.line(a.x, a.y, b.x, b.y, c, width: w * s)
        }

        func sun(_ px: Double, _ py: Double, _ r: Double) {
            circle(px, py, r, SkyPicture.sun)
            for i in 0..<SkyPicture.rays {
                let a = Double(i) * 2 * .pi / Double(SkyPicture.rays)
                let (near, far) = (r * 1.45, r * 1.95)
                line((px + cos(a) * near, py + sin(a) * near), (px + cos(a) * far, py + sin(a) * far), r * 0.3, SkyPicture.sun)
            }
        }

        /// A crescent: its outer arc, then back along the inner one.
        func moon(_ px: Double, _ py: Double, _ r: Double) {
            let steps = 24
            func arc(_ cx: Double, _ cy: Double, _ from: Double, _ to: Double) -> [(x: Double, y: Double)] {
                (0...steps).map { i in
                    let a = (from + (to - from) * Double(i) / Double(steps)) * .pi / 180
                    return at(cx + cos(a) * r, cy + sin(a) * r)
                }
            }
            // The inner circle, as large, sits up and to the right by `d`; they
            // meet where each is 60° to either side of the line between them.
            let d = r * 0.5.squareRoot()
            p.polygon(arc(px, py, 15, 255) + arc(px + d, py - d, 195, 75), night)
        }

        /// A cloud about 18 wide, its flat base at `base`.
        func cloud(_ px: Double, _ base: Double, _ c: RGBA) {
            circle(px + 4.5, base - 4.0, 4.0, c)
            circle(px + 9.0, base - 6.6, 5.4, c)
            circle(px + 14.0, base - 4.4, 4.4, c)
            let a = at(px + 4.5, base - 4.0)
            p.fill(Rect(x: a.x, y: a.y, w: 9.5 * s, h: 4.0 * s), c)
        }
    }

    /// The picture for `sky` in the middle of `r`; at night the moon for the sun.
    static func draw(_ p: Painter, _ r: Rect, _ sky: Sky, day: Bool) {
        let side = min(r.w, r.h)
        let light = p.theme.isLight
        let pen = Pen(p: p, x: r.x + (r.w - side) / 2, y: r.y + (r.h - side) / 2, s: side / 24,
                      cloud: light ? RGBA(0x9A, 0xA7, 0xBC) : RGBA(0xE6, 0xEC, 0xF5), darkCloud: light ? RGBA(0x6F, 0x7B, 0x90) : RGBA(0x9F, 0xAC, 0xC0),
                      night: light ? RGBA(0x7C, 0x8B, 0xC4) : moon)
        switch sky {
        case .clear:
            if day { pen.sun(12, 12, 5.2) } else { pen.moon(12, 12, 7.5) }
        case .partly:
            if day { pen.sun(15.5, 8.5, 3.9) } else { pen.moon(16, 8, 5.2) }
            pen.cloud(1.5, 20, pen.cloud)
        case .cloudy:
            pen.cloud(5.5, 15.5, pen.darkCloud)
            pen.cloud(1.5, 19.5, pen.cloud)
        case .fog:
            pen.cloud(3, 13.5, pen.cloud)
            for (y, from, to) in [(16.5, 4.0, 20.0), (20.0, 6.5, 17.5)] { pen.line((from, y), (to, y), 1.5, pen.darkCloud) }
        case .rain:
            pen.cloud(3, 14.5, pen.cloud)
            for x in [8.0, 12.5, 17.0] { pen.line((x, 17), (x - 1.8, 21), 1.6, drop) }
        case .snow:
            pen.cloud(3, 14, pen.cloud)
            for (x, y) in [(7.0, 17.5), (12.0, 20.5), (17.0, 17.5)] { pen.circle(x, y, 1.3, light ? drop : flake) }
        case .storm:
            pen.cloud(3, 14, pen.darkCloud)
            p.polygon([(13.2, 11.5), (9.0, 17.6), (11.8, 17.6), (10.4, 22.5), (15.2, 15.8), (12.4, 15.8)].map { pen.at($0.0, $0.1) }, sun)
        }
    }
}
