import AppKit
import IOSurface
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct Shots {
    /// One that is forgotten would open as an empty island.
    @Test func everyTabIsRegistered() {
        let makers = PanelFactory.makers
        defer { PanelFactory.makers = makers }
        PanelFactory.makers = [:]
        PanelRegistry.registerAll()
        #expect(Set(PanelFactory.makers.keys) == Set(PanelID.allCases))
    }

    /// Seven signs don't say by themselves what they do. (An ×, a + or an arrow does.)
    @Test func aSignThatDoesNotExplainItselfHasANameUnderThePointer() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost(config: "[notifications]\nsystem = true\n")
        host.fakeApps()
        host.fakeVolumes()
        let notices = host.fakeNotices(), board = host.fakeBoard()
        notices.answer = .success(NotificationsTab.some(Now.date.timeIntervalSince1970))
        let clip = ClipboardPanel(host: host), bell = NotificationsPanel(host: host), walls = WallpapersPanel(host: host)
        for panel in [clip, bell] as [Panel] { panel.start() }
        board.copy(PasteboardContent(text: "42 Rue de la Paix"))
        clip.look()
        walls.pretend(.calm, (0..<6).map { WallPicture(id: "ps-\($0)", title: "") }, current: .yours, cards: [:])
        for (panel, id, name) in [(clip, "clip.clear", "Clear the history"), (clip, "clip.tab:pinned", "Pinned"), (bell, "notice.mute:11", "Mute this app"),
                                  (walls, "wall.daily", "A new picture every day"), (CalendarPanel(host: host), "cal.manage", "Follow a calendar"),
                                  (WidgetsPanel(host: host), "drive.eject:1", "Eject the disk"), (ToolsPanel(host: host), "tools.folder", "The screenshots' folder"),
                                  (clip, "tab:search", "Search")] as [(Panel, String, String)] {
            if panel !== walls { panel.opened() }
            let action = Action(parsing: id), file = id.replacingOccurrences(of: ":", with: "-")
            func drawn(_ on: Action?) -> [String] { TextWork.count { Draw.panel(panel, "names/\(file)", restingOn: on) }.drawn }
            #expect(drawn(action).contains(name) || id == "clip.tab:pinned", "\(id)")
            #expect(Draw.panel(panel, "names/\(file)", restingOn: action)?.hits.region(for: action) != nil, "\(id) is there")
            #expect(id.hasPrefix("tab:") == drawn(action).contains("⌥Space"), "\(id): the key that opens a tab, and only there")
            if !id.hasPrefix("tab:") {
                #expect(Draw.panel(panel, "names/\(file)", restingOn: action)?.saying?.name == name)
                #expect(Draw.panel(panel, "names/none")?.saying == nil)
            }
            panel.closed()
        }
        for panel in [clip, bell] as [Panel] { panel.stop() }
    }

    /// While a list came to rest its texts and symbols still jumped by a whole point, after the boxes around them had stopped.
    @Test func whatIsInAListMovesAsOnePiece() throws {
        let photo = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { r in
            NSColor.red.setFill()
            NSBezierPath(ovalIn: r).fill()
            return true
        }
        /// The rows of pixels of a list scrolled to `offset`, from `offset` on: the same ones each time if nothing in it moves by itself.
        func drawn(_ offset: Double, across: Bool) throws -> [[UInt8]] {
            let image = try #require(Painter.picture(width: 120, height: 120, theme: Theme()) { p in
                var scroll = Scroll()
                scroll.limit = 100
                scroll.jump(to: offset)
                p.scroll(in: Rect(x: 0, y: 0, w: 120, h: 120), contentHeight: 220, across: across, &scroll) { o in
                    let row = Rect(x: across ? 20.25 - o : 20, y: across ? 20 : 20.25 - o, w: 80, h: 31)
                    p.fill(row, RGBA(90, 90, 90), radius: 8)
                    p.symbol("star.fill", in: row.cutLeft(20).0, size: 12)
                    p.image(photo, in: Rect(x: row.x + 22, y: row.y + 6, w: 16, h: 16))
                    p.text("Agx", in: row.cutLeft(42).1, size: 12)
                    p.text("Agx gy", in: Rect(x: row.x, y: row.y + 32, w: 80, h: 30), size: 11, lines: 2, top: true)
                }
            }.image)
            let data = [UInt8](try #require(image.dataProvider?.data as Data?)), px = image.width / 120, by = Int((offset * Double(px)).rounded())
            // (A piece without the scroll bar at the right or below.)
            return (0..<(90 * px)).map { y in
                let from = (across ? y : y + 14 * px - by) * image.bytesPerRow + (across ? 14 * px - by : 0) * 4
                return Array(data[from..<(from + 100 * px * 4)])
            }
        }
        for across in [false, true] {
            let still = try drawn(0, across: across)
            for offset in [0.5, 0.8, 1, 1.5, 2.2, 3.5, 7] {
                #expect(try drawn(offset, across: across) == still, "scrolled by \(offset), across: \(across)")
            }
        }
    }

    /// An app's icon was opened and scaled anew at every draw.
    @Test func aPictureIsMadeReadyOnceForASizeAndDrawnTheRightWayUp() throws {
        var made = 0
        // Red above blue, twice as wide as high.
        let image = NSImage(size: NSSize(width: 64, height: 32), flipped: false) { r in
            made += 1
            NSColor.blue.setFill()
            r.fill()
            NSColor.red.setFill()
            NSRect(x: 0, y: 16, width: 64, height: 16).fill()
            return true
        }
        func drawn(_ size: Double, fit: Bool) throws -> [[UInt8]] {
            let i = try #require(Painter.picture(width: 40, height: 40, theme: Theme()) { p in
                for _ in 0..<10 { p.image(image, in: Rect(x: 0, y: 0, w: size, h: size), fit: fit) }
            }.image)
            let data = [UInt8](try #require(i.dataProvider?.data as Data?)), px = i.width / 40
            // The colours in the middle, from above: red, green, blue, alpha.
            return [4, 14, 26, 36].map { y in Array(data[(y * px * i.bytesPerRow + 20 * px * 4)..<(y * px * i.bytesPerRow + 20 * px * 4 + 4)]) }
        }
        let fit = try drawn(40, fit: true)
        #expect(fit[0][3] == 0 && fit[3][3] == 0, "all of it: room above and below")
        #expect(fit[1][0] > 200 && fit[1][2] < 60 && fit[2][2] > 200 && fit[2][0] < 60, "red above blue: \(fit)")
        #expect(made == 1, "ten draws, made ready once")
        let filled = try drawn(40, fit: false)
        #expect(filled[0][0] > 200 && filled[3][2] > 200, "filled to the edges: \(filled)")
        #expect(made == 2)
        _ = try drawn(40, fit: true)
        #expect(made == 2, "both are kept")
    }

    @Test func aSymbolIsDrawnInItsColourAndTheSameEveryTime() throws {
        func drawn(_ colour: RGBA, times: Int = 1) throws -> [UInt8] {
            let made = Painter.picture(width: 24, height: 24, theme: Theme()) { p in
                for _ in 0..<times { p.symbol("xmark", in: Rect(x: 0, y: 0, w: 24, h: 24), size: 14, color: colour) }
            }
            let image = try #require(made.image), data = try #require(image.dataProvider?.data as Data?)
            return [UInt8](data)
        }
        // The first draw makes the symbol's picture, the second shows that one: no pixel differs.
        let red = try drawn(RGBA(255, 0, 0)), again = try drawn(RGBA(255, 0, 0))
        #expect(red == again)
        // Red and nothing else, and something is there. (Four bytes a pixel: red, green, blue, alpha; colour times alpha.)
        var inked = 0, off = 0
        for i in stride(from: 0, to: red.count, by: 4) {
            if red[i + 3] > 200 { inked += 1 }
            if red[i + 1] != 0 || red[i + 2] != 0 || red[i] != red[i + 3] { off += 1 }
        }
        #expect(inked > 0 && off == 0)
        // Another colour is another picture, not the red one again.
        let blue = try drawn(RGBA(0, 0, 255))
        var wrong = 0
        for i in stride(from: 0, to: blue.count, by: 4) where blue[i] != 0 || blue[i + 2] != blue[i + 3] { wrong += 1 }
        #expect(blue != red && wrong == 0)
    }

    @Test func theTabRowFitsEveryNumberOfTabs() {
        let host = FakeHost()
        for n in [1, 5, 15] {
            let order = Array(PanelID.standard.prefix(n))
            let p = Draw.panel(Panel(id: order[0], host: host), "shell/tabs-\(n)", w: Draw.narrow.w, order: order)
            for id in order { #expect(p?.hits.region(for: Action("tab", id.rawValue)) != nil) }
        }
    }

    @Test func aTabSaysItsNameWhileThePointerIsOnItAndADotWhereSomethingIsNew() {
        let l = Placement.layout(Draw.notch, IslandConfig(), .expanded), order = PanelID.standard
        func look(_ hovered: PanelID?, _ theme: Theme = Theme()) -> CGImage? {
            Draw.picture("shell/name-\(hovered?.rawValue ?? "none")", w: l.rect.w, h: 70, theme: theme) { p in
                p.fill(Rect(x: 0, y: 0, w: l.rect.w, h: 70), theme.tint.alpha(1))
                p.hovered = hovered.map { Action("tab", $0.rawValue) }
                Tabs.draw(p, l.tabRooms, order, active: .calendar, badges: [.notifications: 2])
                p.bounds = l.body
                Tabs.name(p, l.tabRooms, order, active: .calendar, within: l.body)
                #expect(p.overflow.isEmpty, "\(hovered?.rawValue ?? "")")
            }
        }
        func data(_ i: CGImage?) -> Data? { i?.dataProvider?.data as Data? }
        let none = data(look(nil))
        for id in order { #expect((data(look(id)) == none) == false) }
        // In every language, also at the island's two ends.
        for id in [PanelID.music, .widgets, .wallpapers, .controls] {
            Languages.fits("shell/name-\(id.rawValue)", w: l.rect.w, h: 70, theme: Theme()) { p, _ in
                p.hovered = Action("tab", id.rawValue)
                Tabs.name(p, l.tabRooms, order, active: .calendar, within: l.body)
            }
        }
    }

    @Test func everyThemeDrawsReadableText() {
        // Each as it comes, on the Notes tab; "Wallpaper" with the colours of the README's landscape.
        for (name, theme) in Theme.builtins(wallpaper: Draw.shooting ? Draw.sceneTheme() : nil) {
            let host = FakeHost(theme: name)
            host.keep("notes.json", NotesTab.tidy)
            let notes = NotesPanel(host: host)
            notes.opened()
            Draw.panel(notes, "themes/\(name)", theme: theme)
            // Text has to stand out from what is behind it.
            let contrast = abs(theme.text.luminance - theme.tint.luminance)
            #expect(contrast > 0.35, "\(name): text \(theme.text.hex) on \(theme.tint.hex)")
            let accent = abs(theme.accent.luminance - theme.tint.luminance)
            #expect(accent > 0.35, "\(name): accent \(theme.accent.hex) on \(theme.tint.hex)")
        }
    }

    /// A lyrics line, a calendar's event and what was copied can be of any length.
    @Test func ofAVeryLongTextOnlyWhatCanShowIsLaidOut() {
        let accents = "e" + String(repeating: "\u{301}", count: 1_000_000)
        for long in [String(repeating: "minified,", count: 111_112), String(repeating: "ş ", count: 500_000), accents] {
            for lines in [1, 3] {
                let work = TextWork.count {
                    _ = Painter.picture(width: 1200, height: 60, theme: Theme()) { p in
                        #expect(p.measure(long, size: 10, width: 1200, lines: lines).w <= 1200)
                        p.text(long, in: Rect(x: 0, y: 0, w: 1200, h: 60), size: 10, lines: lines)
                    }
                }
                #expect(!work.measured.isEmpty && !work.drawn.isEmpty)
                #expect((work.measured + work.drawn).allSatisfy { $0.unicodeScalars.count <= Painter.longestLine * lines })
            }
        }
    }

    /// Every move of the pointer onto something else draws the whole tab, with all its texts.
    @Test func aTextOnOneLineIsLaidOutOnlyToBeDrawn() {
        func work(_ body: @escaping (Painter) -> Void) -> [Int] {
            let w = TextWork.count { _ = Painter.picture(width: 200, height: 60, theme: Theme(), body) }
            return [w.measured.count, w.drawn.count]
        }
        let r = Rect(x: 0, y: 0, w: 200, h: 60)
        #expect(work { $0.text("one line, however high its place", in: r) } == [0, 1])
        #expect(work { $0.text("one that may take more has to be measured to be centred", in: r, lines: 3) } == [1, 1])
        #expect(work { $0.struck("a line through it is as long as the text", in: r) } == [1, 1])
    }

    @Test func whatIsLaidOutOfALineIsWiderThanTheWidestIsland() {
        let narrowest = String(repeating: "i", count: Painter.longestLine)
        _ = Painter.picture(width: 10, height: 10, theme: Theme()) { p in
            #expect(p.measure(narrowest, size: 8).w > 1200, "so it still ends in “…”")
        }
    }

    @Test func popupsDrawOnANotchAndWithoutOne() {
        let theme = Theme.builtins().first { $0.name == "black" }!.theme
        let notch = ScreenInfo(id: "1", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 33)
        let plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        let popups = [
            Popup(kind: .level(0.62), symbols: ["speaker.wave.2.fill"], title: "Volume"),
            Popup(kind: .word, symbols: ["capslock.fill"], title: "Caps Lock on"),
            Popup(kind: .message, symbols: ["bell.fill"], title: "Stand-up with the whole team", body: "In 5 minutes, room 4"),
            AppServices.news,
        ]
        for (name, screen) in [("notch", notch), ("plain", plain)] {
            for (i, popup) in popups.enumerated() {
                let layout = Placement.layout(screen, IslandConfig(), popup.size)
                let image = Draw.closed("popups/\(name)-\(i)", layout, on: screen, theme: theme) { p in
                    PopupDrawing.draw(p, popup, layout, notch: screen.hasNotch && layout.hanging)
                }
                #expect(image.map(Draw.colours) ?? 0 > 2)
            }
        }
    }

    /// Without a notch, at the least width there is: the number of what is unread stands beside the time, not on it.
    @Test func theNarrowestClosedIslandHasRoomForTheTimeAndTheNumber() throws {
        guard case .slider(let least, _, _, _) = try #require(SettingsModel.row("island.collapsed_w")).control else { return }
        TestClock.set(hour: 20, minute: 0)
        defer { TestClock.reset() }
        let plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        for shape in [Shape.hanging, .floating] {
            for (width, unread) in [(least, 0), (least, 1), (least, 12), (130, 1), (150, 0), (200, 1)] {
                var c = IslandConfig()
                (c.shape, c.collapsedW) = (shape, width)
                let layout = Placement.layout(plain, c, .idle), name = "\(shape)-\(Int(width))-\(unread)"
                let texts = TextWork.look(instead: { $0 }) {
                    Draw.closed("shell/clock-\(name)", layout, on: plain, theme: Theme()) { PopupDrawing.clock($0, layout, notch: false, unread: unread) }
                }
                #expect(texts.first.map { $0.text.string.contains("00") } == true && (texts.last?.text.string == "9+") == (unread == 12))
                var end = 0.0
                for t in texts {
                    let wide = Double(t.text.size().width)
                    #expect(wide <= Double(t.room.width) + 0.5, "\(name): \(t.text.string) is cut")
                    #expect(Double(t.room.minX) >= end, "\(name): \(t.text.string) stands on what is before it")
                    end = Double(t.room.minX) + wide
                }
            }
        }
    }

    @Test func theClosedIslandThatMakesRoomForMenusIsTheNotchOrAThinLine() {
        let theme = Theme.builtins().first { $0.name == "black" }!.theme
        let notch = ScreenInfo(id: "1", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 33)
        let plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        for (name, screen) in [("notch", notch), ("plain", plain)] {
            let clock = Placement.layout(screen, IslandConfig(), .idle).rect
            // A long app's last menu, reaching under the clock's left edge.
            let menu = Rect(x: clock.x - 20, y: 0, w: 40, h: screen.menuBarHeight)
            let size = Placement.roomy(.idle, screen, IslandConfig(), taken: [menu])
            let layout = Placement.layout(screen, IslandConfig(), size)
            #expect(!layout.rect.intersects(menu), "\(name)")
            let image = Draw.closed("shell/room-\(name)", layout, on: screen, theme: theme) { _ in }
            #expect(image != nil)
            if screen.hasNotch { #expect(layout.rect.w == screen.notchWidth && layout.rect.h == screen.notchHeight) }
        }
    }
}

/// A file held over the island, on a pasteboard of its own.
private final class Dragged: NSObject, NSDraggingInfo {
    let draggingPasteboard = NSPasteboard.withUniqueName()
    override init() {
        super.init()
        draggingPasteboard.writeObjects([URL(fileURLWithPath: "/tmp/a.txt") as NSURL])
    }
    var draggingDestinationWindow: NSWindow? { nil }
    var draggingSourceOperationMask: NSDragOperation { .copy }
    var draggingLocation: NSPoint { .zero }
    var draggedImageLocation: NSPoint { .zero }
    var draggedImage: NSImage? { nil }
    var draggingSource: Any? { nil }
    var draggingSequenceNumber: Int { 1 }
    var draggingFormation = NSDraggingFormation.default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }
    func slideDraggedImage(to screenPoint: NSPoint) {}
    func resetSpringLoading() {}
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions, for view: NSView?, classes: [AnyClass],
                                searchOptions: [NSPasteboard.ReadingOptionKey: Any],
                                using block: @escaping (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
}

/// The island itself, told what happens on the Mac. It isn't started, so it has no screen and its window is made but
/// not shown; a test that gives it one makes the window see-through first (AppKit makes one on the main thread only).
@MainActor @Suite struct IslandTests {
    private let host = FakeHost()
    private let reminder = Popup(kind: .message, symbols: ["bell"], title: "Stand-up", canWait: true)

    /// A tab that says when it is opened and closed, and has a field for the keyboard.
    private final class Told: Panel {
        var told: [String] = []
        override func opened() { told.append("opened") }
        override func closed() { told.append("closed") }
        override var keyboardField: String? { "a.field" }
        var takes = false
        override func accepts(_ urls: [URL]) -> Bool { takes }
        var holds = false
        var asked = 0
        override var holdsOpen: Bool {
            asked += 1
            return holds
        }
    }

    private func island() -> IslandController {
        _ = NSApplication.shared
        let island = IslandController(store: ConfigStore(gate: host.gate), services: host.services)
        // The other tests go on in English, whatever this Mac speaks.
        island.store.set(table: "general", key: "language", value: "\"en\"")
        island.heedOnlyTests()
        return island
    }

    @Test func whatIsNewLeadsToSettingsAndLeavesNothingBehind() {
        host.show(AppServices.news) // (whole in every language)
        let island = island()
        defer { island.shutdown() }
        var pages: [String] = [], said = 0
        island.openSettings = { pages.append($0) }
        let watch = NotificationCenter.default.addObserver(forName: IslandController.said, object: nil, queue: nil) { _ in said += 1 }
        defer { NotificationCenter.default.removeObserver(watch) }
        island.show(AppServices.news)
        #expect(island.popup == AppServices.news && said == 0, "the Notifications tab doesn't keep it")
        island.pressed(Press(action: Action("popup"), phase: .up, x: 0, y: 0, rect: .zero))
        #expect(pages == ["about"] && island.popup == nil && !island.isOpen)
        // One without Settings behind it is kept, as before.
        island.show(reminder)
        #expect(said == 1)
    }

    @Test func theVersionIsNotedBesideTheKeptTab() throws {
        try host.gate.write(Data("{\n  \"tab\" : \"todo\"\n}".utf8), to: host.gate.dataDir.appendingPathComponent("state.json"))
        let island = island()
        defer { island.shutdown() }
        let before = island.noteVersion()
        #expect(before.version == nil && before.tab == "todo")
        let now = island.noteVersion()
        #expect(now.version == conduVersion && now.tab == "todo")
    }

    @Test func aReminderThatCameWhileItWasPausedShowsOnceItIsBack() {
        let island = island()
        defer { island.shutdown() }
        island.setPaused(true)
        island.show(reminder)
        #expect(island.popup == nil)
        island.setPaused(false)
        #expect(island.popup == reminder)
        // Paused while it shows: it wasn't seen to the end, so it comes back.
        island.setPaused(true)
        #expect(island.popup == nil)
        island.setPaused(false)
        #expect(island.popup == reminder)
    }

    /// The island as in the app, with a pointer the test places. (`hover_delay_ms` 0: being on it opens it at once.)
    private func hovered() -> (IslandController, says: (NSEvent.EventType, NSPoint) -> Void) {
        let island = island()
        island.store.set(table: "island", key: "hover_delay_ms", value: "0")
        island.pointerOverride = NSPoint(x: -1000, y: -1000)
        island.lookAround(animated: false)
        island.finishAnimation()
        island.e2ePointer = nil
        // What macOS tells the window when the pointer is at `spot`.
        return (island, { kind, spot in
            island.pointerOverride = spot
            let any = NSEvent()
            switch kind {
            case .mouseEntered: island.canvas.mouseEntered(with: any)
            case .mouseExited: island.canvas.mouseExited(with: any)
            default:
                island.canvas.mouseMoved(with: NSEvent.mouseEvent(with: .mouseMoved, location: .zero, modifierFlags: [], timestamp: 0,
                                                                  windowNumber: island.window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!)
            }
        })
    }

    /// The pointer rests on a browser's tabs, say, below the closed island. macOS says by itself that it is on a window that
    /// grew under it (seen on 26 December 2026), and a hand at rest moves it by a point or two.
    @Test func grownUnderAPointerThatLiesStillItDoesNotOpen() {
        let (island, says) = hovered()
        defer { island.shutdown() }
        let closed = island.window.frame, spot = NSPoint(x: closed.midX, y: closed.minY - 10)
        island.pointerOverride = spot
        for _ in 0..<2 {
            island.show(reminder)
            says(.mouseEntered, spot)
            island.finishAnimation()
            #expect(NSMouseInRect(spot, island.window.frame, false), "the popup reaches under it")
            says(.mouseMoved, NSPoint(x: spot.x + 2, y: spot.y - 1))
            #expect(!island.isOpen && island.popup == reminder)
            // It goes again, and another comes: the same.
            island.pressed(Press(action: Action("popup"), phase: .up, x: 0, y: 0, rect: .zero))
            island.finishAnimation()
        }
        // Moved for good, it is on the island.
        island.show(reminder)
        says(.mouseEntered, spot)
        says(.mouseMoved, NSPoint(x: spot.x + 12, y: spot.y))
        #expect(island.isOpen)
    }

    /// Whoever clicks a popup comes to it first, and rests there for longer than it takes the island to open (seen on 31 December 2026).
    @Test func aPopupLeadsWhereItSaysThoughThePointerRestsOnIt() {
        let (island, says) = hovered()
        defer { island.shutdown() }
        let closed = island.window.frame, on = NSPoint(x: closed.midX, y: closed.midY), away = NSPoint(x: closed.midX, y: closed.minY - 900)
        var pages: [String] = []
        island.openSettings = { pages.append($0) }
        island.show(AppServices.news)
        says(.mouseEntered, on)
        #expect(!island.isOpen && island.popup == AppServices.news, "it leads to Settings: that waits for the click")
        Now.offset += 60
        defer { Now.offset = 0 }
        island.timeJumped()
        #expect(island.popup == AppServices.news, "and doesn't go from under the pointer")
        island.pressed(Press(action: Action("popup"), phase: .up, x: 0, y: 0, rect: .zero))
        #expect(pages == ["about"] && !island.isOpen && island.popup == nil)
        says(.mouseExited, away)
        // Not clicked, it goes once the pointer has left.
        island.show(AppServices.news)
        says(.mouseEntered, on)
        Now.offset += 60
        says(.mouseExited, away)
        #expect(island.popup == nil && !island.isOpen)
        // One that leads to a tab opens that one, not the one last used.
        #expect(island.active != .calendar)
        island.show(Popup(kind: .message, symbols: ["bell.fill"], title: "Tea", action: Action("tab", "calendar"), canWait: true))
        says(.mouseEntered, on)
        #expect(island.isOpen && island.active == .calendar)
    }

    /// Closing, the island looks closed after a quarter of a second, and its window is still as large as it was for as long again.
    @Test func whereItStoodOpenIsNotTheIslandAnyMoreOnceItCloses() {
        let (island, says) = hovered()
        defer { island.shutdown() }
        let closed = island.window.frame
        let on = NSPoint(x: closed.midX, y: closed.midY), below = NSPoint(x: closed.midX, y: closed.minY - 150), away = NSPoint(x: closed.midX, y: closed.minY - 900)
        says(.mouseEntered, on)
        island.finishAnimation()
        #expect(island.isOpen && NSMouseInRect(below, island.window.frame, false))
        says(.mouseExited, away)
        island.collapse()
        #expect(NSMouseInRect(below, island.window.frame, false), "the window is still there")
        says(.mouseEntered, below)
        says(.mouseMoved, NSPoint(x: below.x + 20, y: below.y))
        #expect(!island.isOpen)
        // And onto what is the island now: it opens again, in the middle of the movement too.
        says(.mouseMoved, on)
        #expect(island.isOpen)
        // Closed by a key with the pointer where only the open one reached: the island is free for its next coming.
        says(.mouseMoved, below)
        island.collapse()
        says(.mouseMoved, NSPoint(x: below.x + 20, y: below.y))
        #expect(!island.isOpen && !island.pointerInside)
        says(.mouseMoved, on)
        #expect(island.isOpen)
    }

    /// With several screens it follows the pointer, which waits for it there.
    @Test func comeToThePointerFromAnotherScreenItOpens() {
        let (island, says) = hovered()
        defer { island.shutdown() }
        // (The popup makes it take its place anew, and reaches a spot where it was not before, as on another screen.)
        let spot = NSPoint(x: island.window.frame.midX, y: island.window.frame.minY - 10)
        island.placedOn = .zero
        island.pointerOverride = spot
        island.show(reminder)
        says(.mouseEntered, spot)
        #expect(island.isOpen)
    }

    @Test func aSettingThatCannotBeWrittenIsSaid() throws {
        let island = island()
        defer { island.shutdown() }
        // As with a config.toml kept among the user's own files, and a link to it here: Condu doesn't write there.
        let own = host.root.appendingPathComponent("dotfiles.toml"), link = island.store.url
        try Data("[general]\nlanguage = \"en\"\n".utf8).write(to: own)
        try FileManager.default.removeItem(at: link)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: own)
        island.setConfig(table: "music", key: "lyrics", value: "true")
        #expect(island.popup?.title == "Nothing was changed" && island.popup?.body == "config.toml can't be written to")
        #expect(try String(contentsOf: own, encoding: .utf8) == "[general]\nlanguage = \"en\"\n")
        // A file of its own again: nothing more to say.
        try FileManager.default.removeItem(at: link)
        island.setConfig(table: "music", key: "lyrics", value: "true")
        #expect(!island.store.shut && island.config.music.lyrics)
    }

    @Test func whileAPictureOfTheScreenIsTakenItStaysAwayAndAReminderWaits() {
        let island = island()
        defer { island.shutdown() }
        island.expand()
        island.hide(true)
        #expect(!island.isOpen)
        island.show(reminder)
        island.expand()
        #expect(!island.isOpen && island.popup == nil)
        island.hide(false)
        #expect(island.popup == reminder)
        // The menu's pause is the user's: a picture taken meanwhile doesn't end it.
        island.setPaused(true)
        island.hide(true)
        island.hide(false)
        #expect(island.paused && island.popup == nil)
    }

    @Test func theSoundComesWithThePopupNotBeforeItAndOnceForSeveral() {
        TestClock.set()
        defer { TestClock.reset() }
        var heard: [String] = []
        host.services.chime.play = { heard.append($0) }
        let island = island()
        defer { island.shutdown() }
        func event(_ title: String, sound: Bool = true) -> Popup { Popup(kind: .message, symbols: ["calendar"], title: title, canWait: true, sound: sound) }
        island.show(event("Quiet", sound: false))
        #expect(heard.isEmpty)
        Now.offset += 10
        island.timeJumped()
        island.setPaused(true)
        island.show(event("Stand-up"))
        island.show(event("Dentist"))
        #expect(heard.isEmpty, "nobody sees it yet")
        island.setPaused(false)
        #expect(island.popup?.title == "Stand-up" && heard == ["Ping"])
        Now.offset += 10
        island.timeJumped()
        #expect(island.popup?.title == "Dentist" && heard == ["Ping"], "right after the other")
        Now.offset += 60
        island.timeJumped()
        island.show(event("Lunch"))
        #expect(heard == ["Ping", "Ping"])
    }

    @Test func aButtonThatCanChangeNothingSaysSo() throws {
        let island = island()
        defer { island.shutdown() }
        island.setConfig(table: "music", key: "lyrics", value: "true")
        #expect(island.popup == nil && island.config.music.lyrics)
        try host.gate.write(Data("[music\n".utf8), to: island.store.url)
        island.setConfig(table: "music", key: "lyrics", value: "false")
        #expect(island.popup?.title == "Nothing was changed" && island.config.music.lyrics)
    }

    @Test func theNextPopupShowsWhenTheOneBeforeItIsClicked() {
        let island = island()
        defer { island.shutdown() }
        island.show(reminder)
        island.show(Popup(kind: .message, symbols: ["bell"], title: "Call mum", canWait: true))
        #expect(island.popup == reminder)
        island.pressed(Press(action: Action("popup"), phase: .up, x: 0, y: 0, rect: .zero))
        #expect(island.popup?.title == "Call mum")
    }

    @Test func whileTheMacIsLockedAReminderWaits() {
        let island = island()
        defer { island.shutdown() }
        island.lockedOverride = true
        island.show(reminder)
        #expect(island.popup == nil)
        island.lockedOverride = false
        island.timeJumped()
        #expect(island.popup == reminder)
    }

    @Test func itLooksAtTheTimeAgainWhenTheClockIsSetAndWhenTheMacWakes() {
        let island = island()
        defer {
            island.shutdown()
            TestClock.reset()
        }
        for (centre, notice) in [(NotificationCenter.default, Notification.Name.NSSystemClockDidChange),
                                 (NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification)] {
            island.show(reminder)
            Now.offset += 60
            #expect(island.popup == reminder)
            centre.post(name: notice, object: nil)
            #expect(island.popup == nil, "its time is over: \(notice.rawValue)")
        }
    }

    @Test func aKeyPressedWhileItIsHiddenTakesNoKeyboardLater() {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.search: { Told(id: .search, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        // Paused, the settings give it a screen and its tabs, and it still shows no window.
        island.setPaused(true)
        island.configChanged()
        island.toggle(.search)
        #expect(!island.isOpen && island.focusNext == nil)
    }

    @Test func theTabThatTakesTheOpenPlaceOfOneSwitchedOffIsOpened() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Told(id: .notes, host: $0) }, .todo: { Told(id: .todo, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.store.set(table: "", key: "panels", value: "[\"notes\", \"todo\"]")
        island.window.alphaValue = 0
        island.expand()
        island.configChanged()
        island.switchTo(.todo)
        let notes = try #require(island.panel(.notes) as? Told), todo = try #require(island.panel(.todo) as? Told)
        #expect(todo.told == ["opened"])
        notes.told = []
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.configChanged()
        #expect(island.active == .notes && notes.told == ["opened"] && todo.told == ["opened", "closed"])
        // Another tab called for while it is open: the one before it is closed.
        island.store.set(table: "", key: "panels", value: "[\"notes\", \"todo\"]")
        island.configChanged()
        island.expand(.todo)
        #expect(notes.told == ["opened", "closed"] && (island.panel(.todo) as? Told)?.told == ["opened"])
    }

    /// A large picture takes longer to read than the small one that was put up right after it.
    @Test func theThemeHasTheColoursOfThePictureThatIsUpNotOfTheOneReadLast() throws {
        let desk = try #require(host.services.desktop as? MemoryDesktop)
        func putUp(_ name: String, _ colour: RGBA) throws {
            let image = try #require(Painter.picture(width: 32, height: 32, theme: Theme()) { $0.fill(Rect(x: 0, y: 0, w: 32, h: 32), colour) }.image)
            let url = host.gate.dataDir.appendingPathComponent(name)
            try host.gate.write(try #require(Painter.png(image)), to: url)
            desk.shown = [DeskSlot(screen: "1", path: url.path)]
        }
        var reading: [() -> Void] = []
        host.services.work.run = { reading.append($0) }
        let island = island()
        island.store.set(table: "", key: "theme", value: "\"wallpaper\"")
        defer {
            island.store.set(table: "", key: "theme", value: "\"black\"")
            AppServices.syncWallpaperTheme(island)
            island.shutdown()
        }
        try putUp("red.png", RGBA(0xC0, 0x20, 0x20))
        AppServices.syncWallpaperTheme(island)
        try putUp("blue.png", RGBA(0x20, 0x40, 0xC0))
        AppServices.syncWallpaperTheme(island)
        try #require(reading.count == 2)
        reading[1]()
        let blue = island.theme
        reading[0]()
        #expect(blue != Theme() && island.theme == blue)
    }

    @Test func aTabThatHoldsItOpenIsNotAskedWithoutAPause() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Told(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.window.alphaValue = 0
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.store.set(table: "island", key: "collapse_delay_ms", value: "0")
        island.configChanged()
        island.expand(.notes)
        let notes = try #require(island.panel(.notes) as? Told)
        notes.holds = true
        island.pointer(inside: false)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
        #expect(island.isOpen && (1...2).contains(notes.asked), "asked \(notes.asked) times")
        // Nothing holds it any more: it closes by itself.
        notes.holds = false
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
        #expect(!island.isOpen)
    }

    /// Settings' "Manage…" opens it with the pointer elsewhere, and macOS tells of clicks in other apps apart from those in ours.
    @Test func aClickInAnotherWindowOfConduClosesIt() throws {
        let island = island()
        defer { island.shutdown() }
        island.window.alphaValue = 0
        let settings = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
        settings.isReleasedWhenClosed = false
        func click(_ window: NSWindow) throws {
            NSApp.sendEvent(try #require(NSEvent.mouseEvent(with: .leftMouseDown, location: NSPoint(x: 50, y: 5), modifierFlags: [], timestamp: 0,
                                                            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
        }
        settings.alphaValue = 0
        settings.orderFrontRegardless()
        defer { settings.orderOut(nil) }
        island.expand(.calendar)
        try click(island.window)
        #expect(island.isOpen, "a click on the island itself")
        try click(settings)
        #expect(!island.isOpen)
    }

    /// A tab that counts how often it is drawn, and can say that it is moving.
    private final class Counted: Panel {
        var draws = 0
        var moves = false
        override func draw(_ p: Painter, _ r: Rect) {
            draws += 1
            p.text("Counted", in: r)
            if moves { p.requestFrame() }
        }
    }

    @Test func whileItOpensTheTabIsDrawnOnceAndAgainOnlyWhenSomethingChanged() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Counted(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.window.alphaValue = 0
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.configChanged()
        island.expand(.notes)
        let tab = try #require(island.panel(.notes) as? Counted)
        try #require(island.animating, "it is on its way to its size")
        // (Without a run loop AppKit has made no layers yet; showing the window once makes them.)
        island.window.display()
        island.tick()
        let first = tab.draws
        #expect(first >= 1)
        for _ in 0..<5 { island.tick() }
        #expect(tab.draws == first && island.keptFrames == 5, "five frames showed the picture")
        // The picture is in a layer of its own, as large as the open island and cut to the island's shape as it is now.
        let picture = island.picture, cut = try #require((picture.mask as? CAShapeLayer)?.path)
        #expect(!picture.isHidden && picture.contents != nil && picture.opacity >= 0 && picture.opacity <= 1)
        #expect(Double(picture.frame.width) == island.layout.rect.w && Double(picture.frame.height) == island.layout.rect.h)
        #expect(picture.bounds.insetBy(dx: -1, dy: -1).contains(cut.boundingBoxOfPath) && cut.boundingBoxOfPath.height < picture.bounds.height,
                "still on its way: the shape is smaller than the island will be")
        // The tab says that it changed: the next frame shows that, and the ones after it the new picture.
        island.redraw()
        island.tick()
        for _ in 0..<3 { island.tick() }
        #expect(tab.draws == first + 1 && island.keptFrames == 8)
        // A tab that moves by itself is drawn in every frame.
        tab.moves = true
        island.redraw()
        island.tick()
        let moving = tab.draws
        for _ in 0..<3 { island.tick() }
        #expect(tab.draws == moving + 3 && island.keptFrames == 8)
        try #require(island.animating, "still on its way: nothing above waited for the clock")
        // At its size it is drawn as ever.
        tab.moves = false
        island.finishAnimation()
        let there = tab.draws
        island.canvas.display()
        island.canvas.display()
        #expect(!island.animating && tab.draws == there + 2 && island.keptFrames == 8)
        #expect(picture.isHidden && picture.contents == nil, "at its size the tab is drawn, and its picture is gone")
    }

    @Test func whileFramesAreDrawnAnAskedForDrawRidesOnTheNextOne() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Counted(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.window.alphaValue = 0
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.configChanged()
        island.expand(.notes)
        let tab = try #require(island.panel(.notes) as? Counted)
        island.window.display()
        // A list that glides: the tab is drawn in every frame, 60 times a second.
        tab.moves = true
        island.finishAnimation()
        island.tick()
        try #require(island.ticking)
        let before = tab.draws
        // Every turn of the wheel asks for a draw. None of them draws by itself...
        for _ in 0..<5 {
            island.redraw()
            island.canvas.displayIfNeeded()
        }
        #expect(tab.draws == before, "\(tab.draws - before) draws between two frames")
        // ...the next frame shows what they asked for.
        island.tick()
        #expect(tab.draws == before + 1)
        // Nothing moves any more: a draw that is asked for is drawn.
        tab.moves = false
        island.tick()
        try #require(!island.ticking)
        let still = tab.draws
        island.redraw()
        island.canvas.displayIfNeeded()
        #expect(tab.draws == still + 1)
    }

    /// A tab that fills a red patch at its top left and remembers where that was.
    private final class Marked: Panel {
        var given = Rect.zero
        override func draw(_ p: Painter, _ r: Rect) {
            given = r
            p.fill(Rect(x: r.x, y: r.y, w: 20, h: 10), RGBA(255, 0, 0))
        }
    }

    @Test func theIslandIsDrawnIntoSurfacesOfItsOwnTheRightWayUpAndNeverIntoOneOnTheScreen() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Marked(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.window.alphaValue = 0
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.configChanged()
        island.expand(.notes)
        island.finishAnimation()
        // (Without a run loop AppKit has made no layers yet; showing the window once makes them.)
        island.window.display()
        let canvas = island.canvas, scale = Double(island.window.backingScaleFactor)
        canvas.display()
        let first = try #require(canvas.layer?.contents as? IOSurface, "the layer shows a surface, not what AppKit would draw")
        #expect(first.width == Int((Double(canvas.bounds.width) * scale).rounded()) && first.height == Int((Double(canvas.bounds.height) * scale).rounded()))
        // What a pixel holds, counted in points from the island's top left: blue, green, red, alpha.
        func pixel(_ surface: IOSurface, _ x: Double, _ y: Double) -> [UInt8] {
            surface.lock(options: .readOnly, seed: nil)
            defer { surface.unlock(options: .readOnly, seed: nil) }
            let column = Int((Double(canvas.origin.x) + x) * scale), row = Int((Double(canvas.origin.y) + y) * scale)
            let at = surface.baseAddress.advanced(by: row * surface.bytesPerRow + column * 4).assumingMemoryBound(to: UInt8.self)
            return (0..<4).map { at[$0] }
        }
        let tab = try #require(island.panel(.notes) as? Marked), r = tab.given
        #expect(pixel(first, r.x + 10, r.y + 5) == [0, 0, 255, 255], "the patch is where the tab drew it: the top is at the top")
        #expect(pixel(first, r.x + 10, r.maxY - 5) != [0, 0, 255, 255])
        // The next draw goes into another surface: never into the one the layer was handed last...
        canvas.display()
        let second = try #require(canvas.layer?.contents as? IOSurface)
        #expect(second !== first && pixel(second, r.x + 10, r.y + 5) == [0, 0, 255, 255])
        // ...and never into one the window server still holds, which would show a half-drawn frame. With every
        // other one held a new one is made, however many there are: a draw never waits, for it also says what can be clicked.
        var held: [IOSurface] = []
        for _ in 0..<IslandCanvas.most + 2 {
            let before = try #require(canvas.layer?.contents as? IOSurface)
            canvas.surfaces.filter { made in !held.contains { $0 === made } }.forEach {
                $0.incrementUseCount()
                held.append($0)
            }
            canvas.display()
            let drawn = try #require(canvas.layer?.contents as? IOSurface)
            #expect(drawn !== before && !held.contains { $0 === drawn } && pixel(drawn, r.x + 10, r.y + 5) == [0, 0, 255, 255])
        }
        #expect(canvas.surfaces.count > IslandCanvas.most)
        // Let go of by the window server, the spare ones are given back.
        held.forEach { $0.decrementUseCount() }
        canvas.display()
        canvas.display()
        #expect(canvas.surfaces.count <= IslandCanvas.most)
        // Closed, the island holds no more than its small self needs.
        island.collapse()
        island.finishAnimation()
        canvas.display()
        let closed = try #require(canvas.layer?.contents as? IOSurface)
        #expect(closed.height < first.height && canvas.surfaces.allSatisfy { $0.height == closed.height })
    }

    @Test func anAppInFullScreenClosesItAndAVolumeKeyStillShowsItsLevel() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Told(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.window.alphaValue = 0
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.configChanged()
        let rest = island.size
        island.expand(.notes)
        let notes = try #require(island.panel(.notes) as? Told)
        #expect(notes.told == ["opened"] && island.size == .expanded)
        island.fullscreenOverride = true
        island.lookAround(animated: true)
        #expect(!island.isOpen && notes.told == ["opened", "closed"] && !island.window.isVisible)
        var level = Popup(kind: .level(0.5), symbols: ["speaker.wave.2.fill"], title: "Volume")
        level.overFullscreen = true
        island.show(level)
        #expect(island.popup == level && island.size == .level && island.window.isVisible)
        island.fullscreenOverride = false
        island.lookAround(animated: true)
        island.pressed(Press(action: Action("popup"), phase: .up, x: 0, y: 0, rect: .zero))
        #expect(!island.isOpen && island.size == rest && island.window.isVisible && notes.told == ["opened", "closed"])
    }

    @Test func filesNoTabTakesAreNotPromisedACopyWhileTheyMoveOverIt() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Told(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        // Paused it has its tabs and shows no window.
        island.setPaused(true)
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.configChanged()
        let notes = try #require(island.panel(.notes) as? Told)
        let drag = Dragged()
        defer { drag.draggingPasteboard.releaseGlobally() }
        #expect(island.canvas.draggingEntered(drag) == [] && island.canvas.draggingUpdated(drag) == [])
        island.canvas.draggingExited(drag)
        notes.takes = true
        #expect(island.canvas.draggingEntered(drag) == .copy && island.canvas.draggingUpdated(drag) == .copy)
    }

    @Test func filesDraggedOverItAndOnLetItClose() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.notes: { Told(id: .notes, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.window.alphaValue = 0
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        island.store.set(table: "island", key: "collapse_delay_ms", value: "50")
        island.configChanged()
        (island.panel(.notes) as? Told)?.takes = true
        #expect(island.dragEntered([URL(fileURLWithPath: "/tmp/a.txt")]) && island.isOpen)
        // The island grew under the pointer (`settle`); while something is dragged nobody says that the pointer left.
        island.pointer(inside: true)
        island.dragExited()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        #expect(!island.isOpen)
        // Let go of with Esc over it: the pointer is still there, and it stays open.
        #expect(island.dragEntered([URL(fileURLWithPath: "/tmp/a.txt")]))
        island.e2ePointer = true
        island.dragExited()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        #expect(island.isOpen)
    }

    /// What an earlier Condu wrote, letter for letter.
    @Test func theKeptTabIsReadFromTheFileAsItWasAlwaysWritten() throws {
        try host.gate.write(Data("{\n  \"tab\" : \"todo\"\n}".utf8), to: host.gate.dataDir.appendingPathComponent("state.json"))
        #expect(host.kept("state.json", IslandState()).tab == "todo")
    }

    @Test func aPermissionIsAskedForOnceByItsButtonAndOnceRefusedItsPageOpens() throws {
        let mac = host.services.scriptControls()
        let screen = try #require(host.services.screen as? ScriptedScreen), music = try #require(host.services.music as? ScriptedMusic)
        music.players = [.music, .spotify]
        let island = island()
        defer { island.shutdown() }
        var opened: [String] = [], done = 0
        island.openHook = { opened.append($0) }
        let desk = PermissionDesk(island: island)
        func stands(_ p: Permission) {
            mac.names = false
            mac.namesRefused = p == .refused
            mac.darkPermission = p
            screen.permissionNow = p
            music.permissions = [.music: p, .spotify: p]
        }
        func questions() -> [String] {
            mac.did + music.requested.map(\.rawValue) + Array(repeating: "screen", count: screen.questions)
        }
        let all: [(Need, String, SystemSettings.Page)] = [
            (.location, "ask for names", .location), (.screenRecording, "screen", .screenRecording), (.music, "music", .automation),
            (.spotify, "spotify", .automation), (.systemEvents, "ask for system events", .automation),
        ]
        for (i, (need, question, page)) in all.enumerated() {
            stands(.unasked)
            #expect(desk.state(need) == .unasked && questions().count == i, "\(need): looking asks nothing")
            desk.press(need) { done += 1 }
            #expect(questions().count == i + 1 && questions().contains(question) && opened.isEmpty && done > 0, "\(need)")
            stands(.refused)
            desk.press(need) {}
            #expect(questions().count == i + 1 && opened == [page.rawValue], "\(need) refused")
            (opened, done) = ([], 0)
        }
    }

    @Test func withoutItsTabBluetoothIsNotAskedForAndItsPageOpens() {
        let mac = host.services.scriptControls()
        mac.bluetoothPermission = .unasked
        let island = island()
        defer { island.shutdown() }
        var opened: [String] = []
        island.openHook = { opened.append($0) }
        island.store.set(table: "", key: "panels", value: "[\"notes\"]")
        PermissionDesk(island: island).press(.bluetooth) {}
        #expect(opened == [SystemSettings.Page.bluetoothPrivacy.rawValue] && mac.bluetoothQuestions == 0 && !island.isOpen)
    }

    /// Paused, the island doesn't open for the list; macOS asks all the same.
    @Test func bluetoothAskedForWhileTheIslandIsPausedLeavesNobodyListening() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.controls: { ControlsPanel(host: $0) }]
        let mac = host.services.scriptControls()
        mac.bluetoothPermission = .unasked
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.setPaused(true)
        island.configChanged()
        PermissionDesk(island: island).press(.bluetooth) {}
        #expect(!island.isOpen && mac.bluetoothQuestions > 0)
        let panel = try #require(island.panel(.controls))
        #expect(panel.debugState()["watching"] as? [String] == [] && !mac.bluetoothWatched)
    }

    /// The end-to-end tests drive the pointer themselves: the real one, which passes over their island while somebody uses the Mac, has no say.
    @Test func theRealPointerLeavingDoesNotUndoWhatATestSaid() throws {
        let island = island()
        defer { island.shutdown() }
        island.expand()
        island.e2ePointer = true
        island.pointer(inside: true)
        island.canvas.mouseExited(with: try #require(NSEvent.enterExitEvent(with: .mouseExited, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                                                                            context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)))
        #expect(island.pointerInside)
        island.e2ePointer = nil
        island.canvas.mouseExited(with: try #require(NSEvent.enterExitEvent(with: .mouseExited, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                                                                            context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)))
        #expect(!island.pointerInside)
    }

    /// What the closed island shows when more than one thing goes on.
    @Test func whatTheUserStartedComesBeforeWhatIsOnlyComing() throws {
        final class Going: Panel {
            var going = false
            override var isLive: Bool { going }
            override func drawClosed(_ p: Painter, _ layout: IslandLayout) -> Bool {
                p.edge(id == .calendar ? 0.25 : 0.75)
                return true
            }
        }
        let makers = PanelFactory.makers
        PanelFactory.makers = [.calendar: { Going(id: .calendar, host: $0) }, .widgets: { Going(id: .widgets, host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.store.set(table: "island", key: "idle", value: "\"clock\"")
        island.configChanged()
        let event = try #require(island.panel(.calendar) as? Going), timer = try #require(island.panel(.widgets) as? Going)
        func edge() -> Double? {
            island.liveChanged()
            island.finishAnimation()
            return Painter.picture(width: 400, height: 40, theme: Theme()) { island.drawContent($0) }.painter?.edge?.value
        }
        #expect(edge() == nil && island.size == .idle)
        event.going = true
        #expect(edge() == 0.25 && island.size == .collapsed)
        timer.going = true
        #expect(edge() == 0.75, "the timer, though the calendar stands before it")
        timer.going = false
        // Whoever wants a line or nothing gets no wider island because of an event; a timer they started shows.
        for idle in ["line", "hidden"] {
            island.store.set(table: "island", key: "idle", value: "\"\(idle)\"")
            island.configChanged()
            #expect(edge() == nil && island.size == .slim, "\(idle)")
        }
        timer.going = true
        #expect(edge() == 0.75 && island.size == .collapsed)
    }

    /// A reminder was counted by the Calendar and by the Notifications: the closed island said 2.
    @Test func oneReminderCountsOnceThoughItIsListedAmongTheNotificationsToo() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let makers = PanelFactory.makers
        PanelFactory.makers = [.calendar: { CalendarPanel(host: $0) }, .notifications: { NotificationsPanel(host: $0) }]
        host.fakeNotices()
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.configChanged()
        let calendar = try #require(island.panel(.calendar)), notifications = try #require(island.panel(.notifications))
        calendar.fieldCommitted("cal.new", "tea in 2 minutes")
        TestClock.advance(minutes: 2.1)
        #expect(calendar.badge == 1 && notifications.badge == 0)
        #expect(notifications.debugState()["count"] as? Int == 1, "it is listed there all the same")
        // What no other tab counts (a timer that ended) is counted there.
        island.show(Popup(kind: .message, symbols: ["timer"], title: "Time is up", canWait: true))
        #expect(notifications.badge == 1)
    }

    @Test func theTabThatTakesThemKnowsWhileFilesAreHeldOverTheIsland() throws {
        let makers = PanelFactory.makers
        PanelFactory.makers = [.shelf: { ShelfPanel(host: $0) }]
        let island = island()
        defer {
            island.shutdown()
            PanelFactory.makers = makers
        }
        island.configChanged()
        let shelf = try #require(island.panel(.shelf)), file = URL(fileURLWithPath: "/files/a.txt")
        #expect(island.dragEntered([file]) && island.isOpen && shelf.filesHeld)
        island.dragExited()
        #expect(!shelf.filesHeld, "taken away again")
        #expect(island.dragEntered([file]) && shelf.filesHeld)
        island.dropped([file])
        #expect(!shelf.filesHeld && shelf.debugState()["count"] as? Int == 1, "let go")
    }

    @Test func aFieldAskedForBeforeItClosedTakesNoKeyboardWhenItOpensAgain() {
        let island = island()
        defer { island.shutdown() }
        island.expand()
        island.focus("a.field")
        #expect(island.focusNext == "a.field")
        island.collapse()
        #expect(island.focusNext == nil)
    }
}

@Suite struct PanelTests {
    /// What makes a note or "Clear all?" go away: nothing else would draw then.
    @Test func aTabIsDrawnOnceMoreWhenItsNoteIsOver() {
        let host = FakeHost(), panel = Panel(id: .notes, host: host)
        func drawnAgain() -> Int {
            let before = host.redraws, over = DispatchSemaphore(value: 0)
            panel.redraw(after: 0)
            // Waits on the same clock as the tab, which comes first there however late a busy Mac is; a sleep can end before it.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { over.signal() }
            over.wait()
            return host.redraws - before
        }
        #expect(drawnAgain() == 1)
        host.isOpen = false
        #expect(drawnAgain() == 0, "nobody sees it")
    }
}

/// The text fields are put in place after a draw, on the main thread's next turn. (The test runs beside that thread.)
@Suite struct FieldTests {
    /// Never shown, and never asks for the keyboard of the Mac the tests run on.
    private final class Window: NSWindow {
        override func makeKey() {}
    }

    @Test func aFieldGetsTheKeyboardThoughTheTabIsDrawnAgainBeforeItIsThere() {
        func field(focus: Bool) -> FieldRequest {
            FieldRequest(id: "a.field", rect: Rect(x: 0, y: 0, w: 100, h: 20), text: "", placeholder: "", multiline: false,
                         size: 13, focus: focus)
        }
        let window: Window = DispatchQueue.main.sync {
            _ = NSApplication.shared
            let window = Window(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: .borderless,
                                backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            window.contentView = IslandCanvas(frame: .zero)
            return window
        }
        func draw(_ focus: Bool) { (window.contentView as? IslandCanvas)?.setFields([field(focus: focus)]) }
        func keyboard() -> Bool { (window.firstResponder as? NSView).map { $0 !== window.contentView } ?? false }
        DispatchQueue.main.sync {
            draw(true)
            draw(false)
            #expect(!keyboard(), "nothing is put in place while drawing")
        }
        DispatchQueue.main.sync {
            #expect(keyboard())
            // Asked for once: the user may take it elsewhere, and the next draw leaves it there.
            window.makeFirstResponder(window.contentView)
            draw(false)
        }
        DispatchQueue.main.sync { #expect(!keyboard()) }
    }

    /// The text field turns the pointer into a text pointer, and nobody else turns it back.
    @Test func thePointerIsAnArrowAgainBesideAFieldAndWhenTheFieldGoes() throws {
        let canvas: IslandCanvas = DispatchQueue.main.sync {
            _ = NSApplication.shared
            let canvas = IslandCanvas(frame: .zero)
            canvas.setFields([FieldRequest(id: "a.field", rect: Rect(x: 0, y: 0, w: 100, h: 20), text: "", placeholder: "", multiline: false, size: 13, focus: false)])
            return canvas
        }
        try DispatchQueue.main.sync {
            let window = Window(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: .borderless, backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            window.contentView = canvas
            #expect(canvas.subviews.count == 1)
            func move(_ x: Double, _ y: Double) throws {
                canvas.mouseMoved(with: try #require(NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: x, y: 100 - y), modifierFlags: [], timestamp: 0,
                                                                        windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)))
            }
            // (As the text field does it.)
            NSCursor.iBeam.set()
            try move(150, 60)
            #expect(NSCursor.current == .arrow, "beside it")
            try move(50, 10)
            #expect(NSCursor.current == .iBeam, "on it")
            canvas.removeFields()
            #expect(NSCursor.current == .arrow, "gone from under the pointer")
        }
    }

    @Test func aNameWaitsUntilThePointerHasStayedAndGoesWithAPress() throws {
        try DispatchQueue.main.sync {
            _ = NSApplication.shared
            let canvas = IslandCanvas(frame: NSRect(x: 0, y: 0, width: 200, height: 100))
            let bin = Action("a.bin"), other = Action("b.bin")
            for (i, action) in [bin, other].enumerated() { canvas.hits.add(HitRegion(rect: Rect(x: Double(i) * 100, y: 0, w: 100, h: 100), action: action, hover: true, radius: 0, draggable: false)) }
            func event(_ type: NSEvent.EventType, _ x: Double) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: 50), modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0,
                                                clickCount: 1, pressure: 0))
            }
            // (The timer is rung by hand: on a busy Mac a wait of 0.4 s has lasted longer than the half second it stood for.)
            let came = Date()
            canvas.mouseMoved(with: try event(.mouseMoved, 50))
            let first = try #require(canvas.rest)
            #expect(!canvas.rested && first.fireDate >= came.addingTimeInterval(IslandCanvas.restS), "not at once")
            canvas.mouseMoved(with: try event(.mouseMoved, 150))
            #expect(canvas.hovered == other && !canvas.rested && !first.isValid && canvas.rest?.isValid == true, "on to the next: it starts anew")
            canvas.named = true
            canvas.asked = false
            canvas.rest?.fire()
            #expect(canvas.rested && canvas.asked, "now it is drawn")
            canvas.mouseMoved(with: try event(.mouseMoved, 160))
            #expect(canvas.rested, "a small movement on the same button keeps it")
            canvas.mouseDown(with: try event(.leftMouseDown, 160))
            #expect(!canvas.rested && canvas.rest == nil, "pressed: it has served")
        }
    }

    /// A note's first line is its title: larger letters, and nothing more in the text.
    @Test func theFirstLineOfATitledFieldIsLargeWhateverIsTypedIntoIt() throws {
        var told: [String] = []
        final class Owner: CanvasOwner {
            var changed: (String) -> Void = { _ in }
            func draw(_ ctx: CGContext, canvas: IslandCanvas) {}
            func pointerLeft() {}
            func pointerMoved() {}
            func pressed(_ press: Press) {}
            func clickedNothing() {}
            func scrolled(dy: Double, x: Double, y: Double) {}
            func key(_ key: Key) -> Bool { false }
            func fieldChanged(_ id: String, _ text: String) { changed(text) }
            func fieldCommitted(_ id: String, _ text: String) {}
            func dragEntered(_ urls: [URL]) -> Bool { false }
            func dragExited() {}
            func dropped(_ urls: [URL]) {}
            func dragItems(_ action: Action) -> [NSPasteboardWriting] { [] }
            func dragOperations(_ action: Action) -> NSDragOperation { .copy }
            func dragEnded(_ action: Action, operation: NSDragOperation) {}
        }
        let owner = Owner()
        owner.changed = { told.append($0) }
        let canvas: IslandCanvas = DispatchQueue.main.sync {
            _ = NSApplication.shared
            let canvas = IslandCanvas(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
            canvas.owner = owner
            canvas.setFields([FieldRequest(id: "note.1", rect: Rect(x: 0, y: 0, w: 300, h: 160), text: "\nShopping\nmilk 🥛\neggs", placeholder: "", multiline: true,
                                           size: 14, focus: false, style: .titled)])
            return canvas
        }
        try DispatchQueue.main.sync {
            let tv = try #require((canvas.subviews.first as? NSScrollView)?.documentView as? NSTextView)
            func sizes() -> [Double] {
                var at = 0
                return tv.string.components(separatedBy: "\n").map { line in
                    defer { at += (line as NSString).length + 1 }
                    guard !line.isEmpty else { return 0 }
                    return Double((tv.textStorage?.attribute(.font, at: at, effectiveRange: nil) as? NSFont)?.pointSize ?? -1)
                }
            }
            #expect(sizes() == [0, 20, 14, 14])
            #expect(tv.frame.height >= 160, "a click below a short note goes into it")
            // The title is broken in two, then something of several lines comes in at the top.
            tv.insertText("\n", replacementRange: NSRange(location: 5, length: 0))
            #expect(sizes() == [0, 20, 14, 14, 14])
            tv.insertText("Friday\nbread\n", replacementRange: NSRange(location: 0, length: 1))
            #expect(sizes() == [20, 14, 14, 14, 14, 14])
            tv.insertText("", replacementRange: NSRange(location: 0, length: (tv.string as NSString).length))
            tv.insertText("New", replacementRange: NSRange(location: 0, length: 0))
            #expect(sizes() == [20])
        }
        #expect(told.last == "New" && told.contains("Friday\nbread\nShop\nping\nmilk 🥛\neggs"), "the text is only what was typed")
    }

    /// ⌘Z after another note was opened went to the text view of the one before, which is no more: Condu crashed.
    @Test func whatWasTypedCanBeTakenBackUntilTheFieldGoesAndNotAfter() throws {
        let window: Window = DispatchQueue.main.sync {
            _ = NSApplication.shared
            let window = Window(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: .borderless, backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            window.contentView = IslandCanvas(frame: .zero)
            return window
        }
        func show(_ id: String, _ text: String) {
            DispatchQueue.main.sync {
                (window.contentView as? IslandCanvas)?.setFields([FieldRequest(id: id, rect: Rect(x: 0, y: 0, w: 300, h: 160), text: text, placeholder: "",
                                                                               multiline: true, size: 14, focus: true, style: .titled)])
            }
        }
        /// The text view on the screen, and nothing that would keep it alive.
        func look(_ body: (NSTextView) throws -> Void) throws {
            try DispatchQueue.main.sync {
                try autoreleasepool { try body(try #require((window.contentView?.subviews.first as? NSScrollView)?.documentView as? NSTextView)) }
            }
        }
        show("note.1", "Shopping\nmilk")
        try look { tv in
            tv.insertText(" and\neggs", replacementRange: NSRange(location: 13, length: 0))
            #expect(tv.string == "Shopping\nmilk and\neggs")
            tv.undoManager?.undo()
            #expect(tv.string == "Shopping\nmilk", "taken back")
            #expect((tv.textStorage?.attribute(.font, at: 10, effectiveRange: nil) as? NSFont)?.pointSize == 14)
            tv.undoManager?.redo()
            #expect(tv.string == "Shopping\nmilk and\neggs")
        }
        show("note.2", "Garden")
        try look { tv in
            #expect(tv.string == "Garden" && tv.undoManager?.canUndo == false, "the note before is not this one's to take back")
            #expect(window.undoManager?.canUndo != true, "nor does the window remember a text view that is gone")
            tv.insertText("!", replacementRange: NSRange(location: 6, length: 0))
        }
        // The tab puts another text into the same field: what was typed before it has no place in it.
        show("note.2", "x")
        try look { tv in #expect(tv.string == "x" && tv.undoManager?.canUndo == false) }
        // A field of one line is written in by the window's own editor: it too remembers nothing once the field is gone.
        func line(_ fields: [FieldRequest]) { DispatchQueue.main.sync { (window.contentView as? IslandCanvas)?.setFields(fields) } }
        line([FieldRequest(id: "a.field", rect: Rect(x: 0, y: 0, w: 100, h: 20), text: "", placeholder: "", multiline: false, size: 13, focus: true)])
        try DispatchQueue.main.sync {
            let editor = try #require(window.firstResponder as? NSTextView)
            editor.insertText("buy milk", replacementRange: NSRange(location: 0, length: 0))
            #expect(editor.string == "buy milk")
        }
        line([])
        DispatchQueue.main.sync { #expect(window.contentView?.subviews.isEmpty == true && window.undoManager?.canUndo != true) }
    }

    /// A program that types ("buy milk" and Return at once) leaves no moment for a draw in between.
    @Test func whatIsTypedAndEnteredInOneGoDoesNotStayInTheField() throws {
        let window: Window = DispatchQueue.main.sync {
            _ = NSApplication.shared
            let window = Window(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: .borderless, backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            window.contentView = IslandCanvas(frame: .zero)
            return window
        }
        /// The tab wants its field empty: before, and again once it has taken what was entered.
        func draw() {
            DispatchQueue.main.sync {
                (window.contentView as? IslandCanvas)?.setFields([FieldRequest(id: "a.field", rect: Rect(x: 0, y: 0, w: 100, h: 20), text: "", placeholder: "",
                                                                               multiline: false, size: 13, focus: false)])
            }
        }
        draw()
        let field: NSTextField = try DispatchQueue.main.sync { try #require(window.contentView?.subviews.compactMap { $0 as? NSTextField }.first) }
        DispatchQueue.main.sync {
            field.stringValue = "buy milk"
            (window.contentView as? IslandCanvas)?.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        }
        draw()
        #expect(DispatchQueue.main.sync { field.stringValue }.isEmpty)
    }
}
