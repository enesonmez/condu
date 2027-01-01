// Smaller pieces of the island: the row of tabs, how a popup is drawn, the
// closed island's clock, and where the app's own files are.

import AppKit
import ConduCore

enum Tabs {
    /// The tabs at the top of the open island: a picture for each, the open one in a capsule, a dot where something is new.
    static func draw(_ p: Painter, _ rooms: [Rect], _ order: [PanelID], active: PanelID?, badges: [PanelID: Int]) {
        for (id, place) in zip(order, TabRow.places(order.count, rooms)) {
            let r = place.centred(w: place.w - 1, h: 24), on = id == active
            if on { p.fill(r, p.accent, radius: 12) }
            p.hit(r, Action("tab", id.rawValue), radius: 12)
            p.symbol(id.symbols, in: r, size: 13, color: on ? p.onAccent : p.subtext, weight: on ? .semibold : .regular)
            if let n = badges[id], n > 0 { p.circle(r.midX + 9, r.y + 4, 3.5, Painter.orange) }
        }
    }

    /// The name of the tab the pointer is on, under it. Drawn last: it lies over the open tab.
    /// `keys`: those that open one from anywhere, beside its name.
    static func name(_ p: Painter, _ rooms: [Rect], _ order: [PanelID], active: PanelID?, keys: [PanelID: String] = [:], within: Rect) {
        guard let i = order.firstIndex(where: { p.hovered == Action("tab", $0.rawValue) }), order[i] != active else { return }
        capsule(p, tr(order[i].title), key: keys[order[i]] ?? "", at: TabRow.places(order.count, rooms)[i], below: 1, within: within)
    }

    /// A name under what it belongs to, or over it where there is no room below.
    static func capsule(_ p: Painter, _ name: String, key: String = "", at r: Rect, below: Double, within: Rect) {
        let ink = p.theme.isLight ? RGBA.white : RGBA(0x10, 0x10, 0x12)
        let nameW = p.measure(name, size: 11.5, weight: .semibold).w, keyW = key.isEmpty ? 0 : p.measure(key, size: 11.5, weight: .semibold).w + 7
        let w = nameW + keyW + 20, h = 22.0
        let x = clamp(r.midX - w / 2, within.x + 6, max(within.x + 6, within.maxX - w - 6))
        let y = r.maxY + below + h <= within.maxY - 4 ? r.maxY + below : r.y - below - h
        p.fill(Rect(x: x, y: y, w: w, h: h), p.text, radius: h / 2)
        p.text(name, in: Rect(x: x + 10, y: y, w: nameW + 1, h: h), size: 11.5, weight: .semibold, color: ink)
        if !key.isEmpty { p.text(key, in: Rect(x: x + 10 + nameW, y: y, w: keyW + 1, h: h), size: 11.5, weight: .semibold, color: ink.alpha(0.6), align: .right) }
    }
}

enum OpenIsland {
    /// All that is in the open island: the tabs, the open one, and what its edge can do.
    /// `active`: the sign that is lit; none while `panel` is a page of Condu's own.
    static func draw(_ p: Painter, _ layout: IslandLayout, _ panel: Panel, _ order: [PanelID], active: PanelID?, badges: [PanelID: Int], keys: [PanelID: String] = [:]) {
        panel.ground(p, layout.tabGround, body: layout.tabBody)
        Tabs.draw(p, layout.tabRooms, order, active: active, badges: badges)
        p.bounds = layout.tabBody
        panel.draw(p, layout.tabBody)
        p.bounds = nil
        IslandEdge.hit(p, layout)
        Tabs.name(p, layout.tabRooms, order, active: active, keys: keys, within: layout.body)
        if p.rested, let s = p.saying { Tabs.capsule(p, s.name, at: s.at, below: 7, within: layout.body) }
    }
}

enum PopupDrawing {
    static func draw(_ p: Painter, _ popup: Popup, _ layout: IslandLayout, notch: Bool) {
        let whole = Rect(x: 0, y: 0, w: layout.rect.w, h: layout.rect.h)
        p.hit(whole, Action("popup"), hover: false)
        switch popup.kind {
        case .level(let value):
            if notch {
                p.symbol(popup.symbols, in: layout.leftEar.inset(dx: 8, dy: 0), size: 15)
                p.progress(in: layout.rightEar.inset(dx: 14, dy: 0).centred(w: layout.rightEar.w - 28, h: 5), value: value)
            } else {
                let body = layout.body.inset(dx: 14, dy: 0)
                let (icon, rest) = body.cutLeft(24)
                p.symbol(popup.symbols, in: icon, size: 15)
                let (pct, bar) = rest.cutRight(40)
                p.progress(in: bar.inset(dx: 8, dy: 0).centred(w: bar.w - 16, h: 5), value: value)
                p.text("\(Int((value * 100).rounded()))%", in: pct, size: 11.5, weight: .medium, color: p.subtext, align: .right,
                       digits: true)
            }
        case .word:
            if notch {
                p.symbol(popup.symbols, in: layout.leftEar.inset(dx: 8, dy: 0), size: 15)
                p.text(popup.title, in: layout.rightEar.inset(dx: 6, dy: 0), size: 11.5, weight: .medium, align: .centre)
            } else {
                let body = layout.body.inset(dx: 14, dy: 0)
                let (icon, rest) = body.cutLeft(24)
                p.symbol(popup.symbols, in: icon, size: 15)
                p.text(popup.title, in: rest.inset(dx: 6, dy: 0), size: 12, weight: .medium)
            }
        case .message:
            let c = layout.content.inset(dx: 14, dy: 8)
            let (icon, rest) = c.cutLeft(36)
            let spot = icon.centred(w: 36, h: 36)
            p.fill(spot, popup.over ? Painter.orange : p.accent, radius: 18)
            p.symbol(popup.symbols, in: spot, size: 16, color: popup.over ? Painter.onOrange : p.onAccent, weight: .semibold)
            var body = popup.body
            if popup.over { p.edge(1, color: Painter.orange) }
            if let starts = popup.starts {
                let left = starts - WallClock.minutes()
                if (1...60).contains(left) {
                    p.edge(1 - Double(left) / 60)
                    body = "\(trf("In {} min", left)) · \(body)"
                }
            }
            let words = rest.inset(dx: 10, dy: 0)
            if body.isEmpty {
                p.text(popup.title, in: words, size: 13, weight: .bold, lines: 2)
            } else {
                let (top, bottom) = words.inset(dx: 0, dy: 2).cutTop((words.h - 4) * 0.54)
                p.text(popup.title, in: top, size: 14, weight: .bold)
                p.text(body, in: bottom, size: max(11, p.size(of: body, upTo: 12, in: bottom.w, weight: .regular)), color: p.subtext)
            }
        }
    }

    /// A small orange count, as the dot on a tab; more than nine is "9+".
    static func badge(_ p: Painter, _ count: Int, in r: Rect) {
        let d = min(16.0, r.h - 4)
        let box = r.centred(w: d, h: d)
        p.fill(box, Painter.orange, radius: d / 2)
        p.text(count > 9 ? "9+" : "\(count)", in: box, size: 9.5, weight: .bold, color: Painter.onOrange, align: .centre, digits: true)
    }

    /// The closed island with nothing going on: the time, the day and how much is unread.
    static func clock(_ p: Painter, _ layout: IslandLayout, notch: Bool, unread: Int) {
        let now = Now.date
        let time = ClockText.time(now), day = ClockText.day(now)
        if notch {
            p.text(day, in: layout.leftEar.inset(dx: 4, dy: 0), size: 12, weight: .medium, color: p.subtext, align: .centre)
            if unread > 0 {
                let (dot, rest) = layout.rightEar.inset(dx: 4, dy: 0).cutRight(18)
                p.text(time, in: rest, size: 11.5, weight: .bold, align: .centre, digits: true)
                badge(p, unread, in: dot)
            } else {
                p.text(time, in: layout.rightEar.inset(dx: 4, dy: 0), size: 12.5, weight: .bold, align: .centre, digits: true)
            }
        } else {
            let body = layout.body.inset(dx: 12, dy: 0)
            let label = unread > 0 ? body.cutRight(18).1 : body
            let tw = p.measure(time, size: 12, weight: .semibold, digits: true).w
            let dw = p.measure(day, size: 12, weight: .medium).w
            // The day only where there is room for all of it.
            let whole = tw + 8 + dw <= label.w
            let x = label.x + (label.w - (whole ? tw + 8 + dw : tw)) / 2
            p.text(time, in: Rect(x: x, y: label.y, w: tw + 1, h: label.h), size: 12, weight: .semibold, digits: true)
            if whole { p.text(day, in: Rect(x: x + tw + 8, y: label.y, w: dw, h: label.h), size: 12, weight: .medium, color: p.subtext) }
            if unread > 0 { badge(p, unread, in: body.cutRight(18).0) }
        }
    }
}

/// The time and the day as the Mac's region writes them.
public enum ClockText {
    private static let timeFormat: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE d")
        return f
    }()

    public static func time(_ date: Date) -> String {
        // "16:43", or "4:43" where the region counts to twelve: no room for "PM" beside a notch.
        timeFormat.string(from: date).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: "")
            .replacingOccurrences(of: "\u{202F}AM", with: "").replacingOccurrences(of: "\u{202F}PM", with: "")
    }

    public static func day(_ date: Date) -> String {
        dayFormat.string(from: date)
    }
}

/// Where the files that come with the app are: in the bundle, or beside the
/// source while developing and testing.
public enum AppResources {
    public static let folder: URL? = {
        let fm = FileManager.default
        if let override = ProcessInfo.processInfo.environment["CONDU_RESOURCES"] {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        if let bundled = Bundle.main.resourceURL, fm.fileExists(atPath: bundled.appendingPathComponent("lang").path) {
            return bundled
        }
        #if DEBUG
        // …/Sources/ConduKit/Island/IslandParts.swift → the repository's Resources. Not in the app that is
        // handed out: the path would go with it, and in it the name of whoever built it.
        var dir = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { dir.deleteLastPathComponent() }
        let dev = dir.appendingPathComponent("Resources", isDirectory: true)
        return fm.fileExists(atPath: dev.path) ? dev : nil
        #else
        return nil
        #endif
    }()

    public static func url(_ path: String) -> URL? {
        folder?.appendingPathComponent(path)
    }
}

public enum I18nLoader {
    /// Switches to the language the settings say, or the Mac's own.
    public static func apply(_ config: Config) {
        var wanted = config.general.language
        // Tests and screenshots pick the language without a settings file.
        if wanted == "system", let forced = ProcessInfo.processInfo.environment["CONDU_LANG"], !forced.isEmpty { wanted = forced }
        let lang = wanted == "system" ? Lang.matching(Locale.preferredLanguages) : (Lang.from(code: wanted) ?? .en)
        guard lang != I18n.shared.lang || wanted != last else { return }
        last = wanted
        I18n.shared.use(lang, folder: AppResources.url("lang"))
    }

    private static var last = ""
}
