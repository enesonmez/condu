// What the tests of the tabs share: a stand-in for the island (`FakeHost`)
// and a way to draw a tab into a picture without a window.

import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

final class FakeHost: PanelHost {
    var config = Config()
    let gate: FileGate
    var theme: Theme
    let services = Services()
    var isOpen = true
    var away = false
    var onView = true
    var moving = false
    var display = 1
    var redraws = 0
    var collapses = 0
    var hides: [Bool] = []
    var popups: [Popup] = []
    var opened: [URL] = []
    var revealed: [URL] = []
    var sets: [String] = []
    var switched: [PanelID] = []
    var focused: [String] = []
    var liveChanges = 0
    let root: URL

    init(config text: String = "", theme: String = "black") {
        // The README is in English: its numbers too, whatever region this Mac is set to.
        if Draw.shooting { UserDefaults.standard.setVolatileDomain(["AppleLocale": "en_US"], forName: UserDefaults.argumentDomain) }
        Languages.listen()
        root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-kit-\(UUID().uuidString.prefix(8))")
        gate = FileGate(dataDir: root.appendingPathComponent("data"), tempDir: root.appendingPathComponent("tmp"),
                        home: root.appendingPathComponent("home"))
        try? gate.makeDirectory(gate.dataDir)
        try? gate.makeDirectory(gate.tempDir)
        config = Config.parse(text).0
        // What the test started with stays when a tab sets one more key.
        self.text = text
        self.theme = Theme.builtins().first { $0.name == theme }?.theme ?? Theme()
        // No test reaches the internet or the real desktop, and slow work is done on the spot.
        services.slots["net"] = NoNet() as NetSource
        services.slots["desktop"] = MemoryDesktop() as Desktop
        services.slots["work"] = Work.inline
        // Nor does any test read this Mac or touch one of its switches, unless it asks for the real thing by name.
        services.slots["usage"] = ScriptedUsage() as UsageSource
        services.slots["processes"] = ScriptedProcesses() as ProcessSource
        services.slots["notices"] = ScriptedNotices() as NoticeSource
        services.slots["music"] = ScriptedMusic() as MusicSource
        services.scriptControls()
        // No program is started, the screen isn't read and no window of macOS' opens.
        services.slots["runner"] = ScriptedRunner() as Runner
        services.slots["screen"] = ScriptedScreen(gate: gate) as ScreenSource
        services.slots["picker"] = ScriptedPicker() as FilePicker
        // And no file is converted for real unless a test asks for the real converter by name.
        services.slots["converter"] = ScriptedConverter() as Converter
        // Nor are the user's clipboard, files and drives looked at.
        fakeSources()
        fakeBoard()
        fakeVolumes()
        // Nor is anything heard: the real sound wakes "Hey Siri" and with it the microphone.
        services.chime.play = { _ in }
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    var onRedraw: () -> Void = {}
    func redraw() {
        redraws += 1
        onRedraw()
    }
    func collapse() { collapses += 1; isOpen = false }
    func hide(_ on: Bool) { hides.append(on); if on { isOpen = false } }
    func show(_ popup: Popup) {
        popups.append(popup)
        Languages.fits(popup)
    }
    func open(_ url: URL) { opened.append(url) }
    func reveal(_ url: URL) { revealed.append(url) }
    func setConfig(table: String, key: String, value: String) {
        sets.append("\(table).\(key)=\(value)")
        // As the real one does: the text is edited and read again.
        text = ConfigEdit.set(text, table: table, key: key, value: value)
        config = Config.parse(text).0
        onConfig?()
    }
    /// The app tells every tab of a new config. A test whose tab needs that names it here.
    var onConfig: (() -> Void)?
    func switchTo(_ panel: PanelID) { switched.append(panel) }
    func focus(_ field: String) { focused.append(field) }
    func liveChanged() { liveChanges += 1 }
    private var text = ""
}

enum Draw {
    /// The room a tab has in the open island on this Mac's notch (the least
    /// there is), at the usual width and at the narrowest.
    static let usual = (w: 608.0, h: 204.0)
    static let narrow = (w: 468.0, h: 204.0)

    /// A screen with this Mac's notch.
    static let notch = ScreenInfo(id: "notch", width: 1470, height: 956, notchX: 645.5, notchWidth: 179, notchHeight: 32, menuBarHeight: 32)

    /// The island's edge, as the island draws it on what a tab asked for.
    static func edge(_ p: Painter, _ l: IslandLayout) {
        guard let edge = p.edge else { return }
        let r = Rect(x: 0, y: 0, w: l.rect.w, h: l.rect.h)
        p.ctx.saveGState()
        p.ctx.addPath(IslandShape.path(r, radius: l.radius, shoulder: l.shoulder, hanging: l.hanging))
        p.ctx.clip()
        IslandEdge.draw(p.ctx, edge, theme: p.theme, r, radius: l.radius, shoulder: l.shoulder, hanging: l.hanging)
        p.ctx.restoreGState()
    }

    /// Draws `panel` as the open island shows it and checks the picture:
    /// something was drawn, and nothing left the tab's room. In every other
    /// language it has to fit too, at the narrowest (`Languages.fits`). With
    /// CONDU_SHOTS set the picture is also written there as `name`.png.
    @discardableResult
    static func panel(_ panel: Panel, _ name: String, w: Double = usual.w, h: Double = usual.h, theme: Theme? = nil,
                      order: [PanelID] = PanelID.standard, badges: [PanelID: Int] = [:], restingOn: Action? = nil, own: Bool = false, sourceLocation: SourceLocation = #_sourceLocation) -> Painter? {
        // Pictures for the README stand on a landscape (`Scene.swift`).
        let theme = theme ?? (shooting ? readme : panel.host.theme)
        var island = IslandConfig()
        (island.expandedW, island.expandedH) = (w + 52, h + 56)
        let layout = Placement.layout(notch, island, .expanded)
        let shoulder = layout.shoulder, top = layout.topInset, width = layout.rect.w, height = layout.rect.h
        // First, so that what the tab keeps of a draw (where a row stands) is of the one that is given back.
        Languages.fits(name, w: narrow.w, h: h, theme: theme, sourceLocation: sourceLocation) { p, room in panel.draw(p, room) }
        let mx = shooting ? around.side : 0, mb = shooting ? around.below : 0
        let (image, painter) = Painter.picture(width: width + 2 * mx, height: height + mb, theme: theme) { p in
            // As in the island: the shape includes the shoulders, and the tab sits 14 points inside its body.
            let shape = IslandShape.path(Rect(x: mx, y: 0, w: width, h: height), radius: layout.radius, shoulder: shoulder, hanging: true)
            if shooting {
                backdrop(p, w: width + 2 * mx, h: height + mb, shape: shape, theme: theme,
                         notch: Rect(x: mx + (width - 179) / 2, y: -8, w: 179, h: top + 8))
                p.ctx.translateBy(x: CGFloat(mx), y: 0)
            } else {
                p.ctx.addPath(shape)
                p.ctx.setFillColor(theme.tint.alpha(1).cg)
                p.ctx.fillPath()
            }
            // Cut to the island's shape, as on the screen.
            p.ctx.saveGState()
            p.ctx.addPath(IslandShape.path(Rect(x: 0, y: 0, w: width, h: height), radius: layout.radius, shoulder: shoulder, hanging: true))
            p.ctx.clip()
            (p.hovered, p.rested) = (restingOn, restingOn != nil)
            OpenIsland.draw(p, layout, panel, order, active: own ? nil : panel.id, badges: badges, keys: [.search: "⌥Space"])
            p.ctx.restoreGState()
            edge(p, layout)
        }
        guard let image = image, let painter = painter else {
            Issue.record("\(name): no picture", sourceLocation: sourceLocation)
            return nil
        }
        #expect(painter.overflow.isEmpty, "\(name): \(painter.overflow.joined(separator: "; "))", sourceLocation: sourceLocation)
        #expect(Draw.colours(image) > 3, "\(name): nothing was drawn", sourceLocation: sourceLocation)
        save(image, name)
        return painter
    }

    /// Any picture drawn by `body`, checked and saved the same way.
    @discardableResult
    static func picture(_ name: String, w: Double, h: Double, theme: Theme, _ body: (Painter) -> Void) -> CGImage? {
        let (image, _) = Painter.picture(width: w, height: h, theme: theme, body)
        if let image = image { save(image, name) }
        return image
    }

    static func save(_ image: CGImage, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["CONDU_SHOTS"], !dir.isEmpty, let png = Painter.png(image) else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? png.write(to: url)
    }

    /// How many different colours a sample of the picture has.
    static func colours(_ image: CGImage) -> Int {
        guard let data = image.dataProvider?.data as Data? else { return 0 }
        var seen = Set<UInt32>()
        let step = max(4, (data.count / 4 / 6000) * 4)
        var i = 0
        while i + 3 < data.count {
            var pixel = UInt32(data[i]) << 24
            pixel |= UInt32(data[i + 1]) << 16
            pixel |= UInt32(data[i + 2]) << 8
            pixel |= UInt32(data[i + 3])
            seen.insert(pixel)
            if seen.count > 64 { break }
            i += step
        }
        return seen.count
    }

    /// Clicks what the tab drew under `action`, as the island would.
    static func click(_ panel: Panel, _ painter: Painter?, _ action: String) -> Bool {
        let wanted = Action(parsing: action)
        guard let region = painter?.hits.region(for: wanted) else { return false }
        for phase in [Press.Phase.down, .up] {
            panel.press(Press(action: region.action, phase: phase, x: region.rect.midX, y: region.rect.midY, rect: region.rect))
        }
        return true
    }
}

/// Counts the work done on texts while `body` runs: those laid out only to be measured, those drawn, and how many were
/// folded to be searched.
enum TextWork {
    private(set) static var measured: [String] = []
    private(set) static var drawn: [String] = []
    private(set) static var folded = 0
    private(set) static var counting = false
    private static var seen: ((NSAttributedString, CGRect) -> Void)?
    private static var instead: ((String) -> String)?

    /// Every text drawn while `body` runs, with the room it was given. Each is measured and drawn as `instead` says.
    static func look(instead: @escaping (String) -> String, _ body: () -> Void) -> [(text: NSAttributedString, room: CGRect)] {
        var all: [(text: NSAttributedString, room: CGRect)] = []
        seen = { all.append(($0, $1)) }
        self.instead = instead
        swap()
        body()
        swap()
        seen = nil
        self.instead = nil
        return all
    }

    fileprivate static func shown(_ a: NSAttributedString) -> NSAttributedString {
        guard a.length > 0, let words = instead?(a.string), words != a.string else { return a }
        return NSAttributedString(string: words, attributes: a.attributes(at: 0, effectiveRange: nil))
    }

    static func count(_ body: () -> Void) -> (measured: [String], drawn: [String], folded: Int) {
        measured = []
        drawn = []
        folded = 0
        counting = true
        swap()
        body()
        swap()
        counting = false
        return (measured, drawn, folded)
    }

    private static func swap() {
        for (type, real, counted): (AnyClass, Selector, Selector) in [
            (NSString.self, #selector(NSString.folding(options:locale:)), #selector(NSString.countedFolding(options:locale:))),
            (NSAttributedString.self, #selector(NSAttributedString.boundingRect(with:options:)), #selector(NSAttributedString.countedRect(with:options:))),
            (NSAttributedString.self, #selector(NSAttributedString.draw(with:options:)), #selector(NSAttributedString.countedDraw(with:options:))),
        ] {
            method_exchangeImplementations(class_getInstanceMethod(type, real)!,
                                           class_getInstanceMethod(type, counted)!)
        }
    }

    fileprivate static func measure(_ s: String) { if counting { measured.append(s) } }
    fileprivate static func draw(_ s: NSAttributedString, _ room: CGRect) {
        if counting { drawn.append(s.string) }
        seen?(s, room)
    }
    fileprivate static func fold() { folded += 1 }
}

private extension NSString {
    @objc dynamic func countedFolding(options: NSString.CompareOptions, locale: Locale?) -> String {
        TextWork.fold()
        return countedFolding(options: options, locale: locale)
    }
}

// While counting, each of these stands in for the real one, and its own name calls the real one.
private extension NSAttributedString {
    @objc dynamic func countedRect(with size: NSSize, options: NSString.DrawingOptions) -> NSRect {
        TextWork.measure(string)
        return TextWork.shown(self).countedRect(with: size, options: options)
    }

    @objc dynamic func countedDraw(with rect: NSRect, options: NSString.DrawingOptions) {
        let a = TextWork.shown(self)
        TextWork.draw(a, rect)
        a.countedDraw(with: rect, options: options)
    }
}

/// The clock the app reads, set to a moment of the test's choosing.
enum TestClock {
    /// A Monday, 14:05 on the wall, in whatever zone the Mac is in.
    static let monday = Day(year: 2026, month: 12, day: 7)

    static func set(_ day: Day = monday, hour: Int = 14, minute: Int = 5) {
        let wanted = WallClock.date(minutes: day.number * 1440 + hour * 60 + minute)
        Now.offset = wanted.timeIntervalSince(Date())
        Now.ranBefore = max(0, -Now.offset)
    }

    static func advance(minutes: Double) {
        Now.offset += minutes * 60
        NotificationCenter.default.post(name: ControlServer.clockMoved, object: nil)
    }

    static func reset() {
        Now.offset = 0
        Now.ranBefore = 0
    }

    static var now: Int { WallClock.minutes() }
}

extension FakeHost {
    /// Puts a file into the data folder as the app would have left it.
    func keep<T: Codable>(_ name: String, _ value: T) {
        Kept<T>(name, gate: gate).save(value)
    }

    func kept<T: Codable>(_ name: String, _ fallback: T) -> T {
        Kept<T>(name, gate: gate).load(fallback)
    }
}

/// Work that waits until the test lets it go: for what happens while an answer is still under way.
final class HeldWork {
    private var jobs: [() -> Void] = []

    init(_ host: FakeHost) {
        let work = Work.inline
        work.run = { self.jobs.append($0) }
        work.inTurn = { self.jobs.append($0) }
        host.services.slots["work"] = work
    }

    /// Does what waits, but not what that asks for in turn. Gives how much it was.
    @discardableResult
    func release() -> Int {
        let now = jobs
        jobs = []
        now.forEach { $0() }
        return now.count
    }
}
