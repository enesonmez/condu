// The Settings window, built and drawn without being shown: what it says about
// macOS' permissions, and that every page fits in every language.

import AppKit
import ConduCore
@testable import ConduKit
import Testing

/// On the main thread: AppKit makes a window nowhere else, shown or not.
@MainActor @Suite struct SettingsWindowTests {
    /// A window over its own config, on a Mac that says what `states` says.
    @MainActor final class Mac {
        let host = FakeHost()
        var states: [Need: Permission] = [:]
        var pressed: [Need] = []
        var changes = 0
        /// One without a notch, so that no size is left out for it; and what folds is open.
        var screen = ScreenInfo(id: "plain", width: 1920, height: 1080)
        let settings: SettingsController

        init(_ config: String = "") {
            _ = NSApplication.shared
            if !config.isEmpty { try? host.gate.write(Data(config.utf8), to: host.gate.dataDir.appendingPathComponent("config.toml")) }
            settings = SettingsController(store: ConfigStore(gate: host.gate))
            settings.screens = { [weak self] in [self?.screen ?? Draw.notch] }
            settings.unfolded = true
            settings.permission = { [weak self] in self?.states[$0] ?? .unknown }
            settings.onPermission = { [weak self] in self?.pressed.append($0) }
            settings.onPermissionsChanged = { [weak self] in self?.changes += 1 }
        }

        /// The page as it stands in the window, as a picture too (which takes ten times as long as looking whether it fits).
        func draw(_ page: String, _ name: String, picture: Bool = true) {
            settings.prepare(page: page)
            guard let root = settings.window?.contentView else {
                Issue.record("no window")
                return
            }
            root.layoutSubtreeIfNeeded()
            if picture {
                guard let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds) else {
                    Issue.record("no picture")
                    return
                }
                root.cacheDisplay(in: root.bounds, to: rep)
                if let image = rep.cgImage {
                    #expect(Draw.colours(image) > 3, "\(name): nothing was drawn")
                    Draw.save(image, name)
                }
            }
            // No line is wider than its page, and none is cut off.
            for text in SettingsWindowTests.all(NSTextField.self, in: root) where !text.isEditable && text.lineBreakMode == .byTruncatingTail {
                #expect(text.frame.width + 0.5 >= text.cell!.cellSize.width || settings.store.config.notifications.mute.contains(text.stringValue), "\(name): \"\(text.stringValue)\" is cut")
            }
            for text in SettingsWindowTests.all(NSTextField.self, in: root) where !text.isEditable && text.superview is NSStackView {
                let frame = text.convert(text.bounds, to: root)
                #expect(frame.maxX <= root.bounds.maxX - 20, "\(name): \"\(text.stringValue)\" leaves the window")
            }
            for b in SettingsWindowTests.all(NSButton.self, in: root) where b.identifier != nil {
                // What is seen of it: built with an older Xcode its frame is 6 points wider at each side.
                let frame = b.convert(b.alignmentRect(forFrame: b.bounds), to: root)
                #expect(frame.maxX <= root.bounds.maxX - 20 && frame.width + 0.5 >= b.intrinsicContentSize.width, "\(name): the button \"\(b.title)\" doesn't fit")
            }
        }
    }

    static func all<V: NSView>(_ kind: V.Type, in view: NSView) -> [V] {
        (view as? V).map { [$0] } ?? view.subviews.flatMap { all(kind, in: $0) }
    }

    @Test func belowASettingStandsThePermissionItNeeds() {
        let mac = Mac("[popups]\nwifi = true\n")
        mac.states = [.accessibility: .refused, .location: .unasked, .bluetooth: .allowed]
        mac.draw("popups", "settings/popups")
        #expect(mac.settings.needs["popups.caps_lock"]?.mark == .missing && mac.settings.needs["popups.bluetooth"]?.mark == .good)
        #expect(mac.settings.needs["popups.wifi"]?.button == "Allow…")
        mac.settings.pressNeed("popups.wifi")
        mac.settings.pressNeed("popups.bluetooth")
        #expect(mac.pressed == [.location], "one that is there has no button")
        // Given in System Settings beside the window: it shows by itself, and is told once.
        mac.settings.lookAtPermissions()
        #expect(mac.changes == 0)
        mac.states[.accessibility] = .allowed
        mac.settings.lookAtPermissions()
        mac.settings.lookAtPermissions()
        #expect(mac.settings.needs["popups.caps_lock"]?.mark == .good && mac.changes == 1)
        mac.draw("popups", "settings/popups-allowed")
        mac.draw("general", "settings/general")
        #expect(mac.settings.needs.isEmpty)
    }

    /// The box about updates goes to the top then, with what the new one brings below its button.
    @Test func aNewerConduSaysInSettingsWhatItBrings() throws {
        let mac = Mac()
        func labels() throws -> [String] { Self.all(NSTextField.self, in: try #require(mac.settings.window?.contentView)).map(\.stringValue) }
        mac.draw("general", "settings/general", picture: false)
        #expect(try #require(labels().firstIndex(of: "Updates")) > labels().firstIndex(of: "Language") ?? .max)
        mac.settings.says = { $0 == "action.update" ? ("Condu 9.0.0 is out", "Install and restart") : nil }
        mac.settings.brings = { [("A thing", "What it does."), ("Another", "And so on."), ("A third", "With more words than the others, so that it takes two lines.")] }
        mac.draw("general", "settings/general-newer")
        let now = try labels()
        #expect(try #require(now.firstIndex(of: "Updates")) < #require(now.firstIndex(of: "Language")))
        #expect(now.contains("A third") && now.contains("Condu 9.0.0 is out"))
    }

    /// Nothing is set for it: the window's colours are the Mac's appearance.
    @Test func itFollowsTheMacsLightAndDark() throws {
        let app = NSApplication.shared
        defer { app.appearance = nil }
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        var grounds: [CGFloat] = []
        for (name, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            app.appearance = NSAppearance(named: look)
            let mac = Mac("[popups]\nwifi = true\n[notifications]\nmute = [\"Mail\"]\n")
            mac.states = [.accessibility: .allowed, .fullDisk: .allowed, .screenRecording: .refused, .location: .unasked, .bluetooth: .allowed]
            for page in SettingsModel.pages() { mac.draw(page.id, "settings-\(name)/\(page.id)", picture: page.id == "island" || Draw.shooting) }
            mac.settings.unfolded = true
            mac.draw("island", "settings-\(name)/island-open", picture: Draw.shooting)
            let root = try #require(mac.settings.window?.contentView), rep = try #require(root.bitmapImageRepForCachingDisplay(in: root.bounds))
            mac.settings.prepare(page: "general")
            root.layoutSubtreeIfNeeded()
            root.cacheDisplay(in: root.bounds, to: rep)
            grounds.append(try #require(rep.colorAt(x: rep.pixelsWide - 20, y: rep.pixelsHigh - 20)).brightnessComponent)
        }
        #expect(grounds[0] > 0.9 && grounds[1] < 0.2)
        // Also one that is open while the Mac changes.
        let open = Mac()
        open.settings.prepare(page: "music")
        let page = try #require(open.settings.window?.contentView)
        func ground() -> CGFloat {
            page.displayIfNeeded()
            return page.layer?.backgroundColor.flatMap(NSColor.init(cgColor:))?.usingColorSpace(.sRGB)?.brightnessComponent ?? -1
        }
        app.appearance = NSAppearance(named: .aqua)
        #expect(ground() > 0.9)
        app.appearance = NSAppearance(named: .darkAqua)
        #expect(ground() < 0.2)
        // The window's own buttons stand over the list, and over none of its lines.
        // (As pictures, page after page, they are the guide's: in English, light, and with Condu's icon.)
        app.appearance = NSAppearance(named: .aqua)
        I18n.shared.use(.en, folder: AppResources.url("lang"))
        let mac = Mac()
        mac.states = [.accessibility: .allowed, .fullDisk: .allowed, .screenRecording: .allowed, .location: .unasked, .bluetooth: .allowed]
        mac.draw("island", "settings/island")
        let w = try #require(mac.settings.window), frame = try #require(w.contentView?.superview), list = try #require(Self.all(NSTableView.self, in: frame).first)
        let close = try #require(w.standardWindowButton(.closeButton)), first = list.convert(list.rect(ofRow: 0), to: nil)
        #expect(close.convert(close.bounds, to: nil).minY >= first.maxY && w.titleVisibility == .hidden)
        guard Draw.shooting else { return }
        app.applicationIconImage = AppResources.url("AppIcon.icns").flatMap(NSImage.init(contentsOf:))
        defer { app.applicationIconImage = nil }
        for page in SettingsModel.pages() {
            mac.settings.prepare(page: page.id)
            frame.layoutSubtreeIfNeeded()
            let rep = try #require(frame.bitmapImageRepForCachingDisplay(in: frame.bounds))
            frame.cacheDisplay(in: frame.bounds, to: rep)
            if let image = rep.cgImage { Draw.save(image, "settings/window-\(page.id)") }
        }
    }

    @Test func thePermissionsPageShowsThemAll() {
        let mac = Mac()
        mac.states = [.accessibility: .allowed, .fullDisk: .refused, .screenRecording: .allowed, .location: .unasked, .bluetooth: .refused]
        mac.draw("permissions", "settings/permissions")
        #expect(mac.settings.needs.count == Need.allCases.count)
        mac.draw("notifications", "settings/notifications")
        mac.draw("tools", "settings/tools")
    }

    @Test func anotherLanguageShowsInTheWholeWindowAtOnce() throws {
        let mac = Mac()
        mac.settings.prepare(page: "popups")
        let root = try #require(mac.settings.window?.contentView)
        let list = try #require(Self.all(NSTableView.self, in: root).first)
        func names() -> [String] {
            (0..<list.numberOfRows).compactMap { row in
                (list.view(atColumn: 0, row: row, makeIfNecessary: true) as? NSTableCellView)?.textField?.stringValue
            }
        }
        // (A tab's own page is found under "Tabs".)
        let listed = SettingsModel.pages().filter { $0.tab == nil }
        #expect(names() == listed.map(\.title) && mac.settings.window?.title == "Condu Settings")
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        mac.settings.refresh()
        #expect(names().first == "Genel" && names() == listed.map { tr($0.title) })
        #expect(mac.settings.window?.title == tr("Condu Settings") && tr("Condu Settings") != "Condu Settings")
        // And the page on view stays.
        #expect(list.selectedRow == listed.firstIndex { $0.id == "popups" })
        #expect(mac.settings.needs["popups.caps_lock"] != nil)
    }

    /// The window as the app has it, showing what its own changes did to the file.
    private func following(_ page: String, _ config: String = "") throws -> (Mac, NSWindow) {
        let mac = Mac(config)
        mac.settings.store.onChange = { [weak mac] in mac?.settings.refresh() }
        mac.settings.prepare(page: page)
        return (mac, try #require(mac.settings.window))
    }

    private func control<V: NSView>(_ kind: V.Type, _ id: String, _ w: NSWindow) throws -> V {
        let root = try #require(w.contentView)
        return try #require(Self.all(kind, in: root).first { $0.identifier?.rawValue == id })
    }

    /// The row whose field is written in.
    private func written(_ w: NSWindow) -> String? {
        ((w.firstResponder as? NSTextView)?.delegate as? NSTextField)?.identifier?.rawValue
    }

    private func aTurn(_ mode: RunLoop.Mode = .default) { RunLoop.main.run(mode: mode, before: Date(timeIntervalSinceNow: 0.05)) }

    @Test func theNextControlKeepsTheKeyboardWhenWhatWasWrittenIsTaken() throws {
        let (mac, w) = try following("widgets")
        let key = try control(NSTextField.self, "widgets.place", w)
        #expect(w.makeFirstResponder(key))
        var editor = try #require(w.firstResponder as? NSTextView)
        editor.insertText("Lisbon", replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
        // On to the next one, as Tab goes with keyboard navigation switched on in macOS.
        #expect(w.makeFirstResponder(try control(NSPopUpButton.self, "widgets.unit", w)))
        aTurn()
        #expect(mac.settings.store.config.widgets.place == "Lisbon")
        #expect(w.firstResponder === (try control(NSPopUpButton.self, "widgets.unit", w)))
        // And back.
        #expect(w.makeFirstResponder(try control(NSTextField.self, "widgets.place", w)))
        // Written in and left there, with the caret in the middle: so it stays when the file is edited elsewhere.
        editor = try #require(w.firstResponder as? NSTextView)
        editor.insertText("Porto and", replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
        editor.setSelectedRange(NSRange(location: 2, length: 3))
        #expect(mac.settings.store.set(table: "widgets", key: "unit", value: "\"celsius\""))
        aTurn()
        editor = try #require(w.firstResponder as? NSTextView)
        #expect(try control(NSPopUpButton.self, "widgets.unit", w).titleOfSelectedItem == "°C")
        #expect(written(w) == "widgets.place" && editor.string == "Porto and")
        #expect(editor.selectedRange() == NSRange(location: 2, length: 3))
        #expect(mac.settings.store.config.widgets.place == "Lisbon", "not finished yet, so not taken")
        mac.draw("widgets", "settings/widgets-writing")
        // Another page is opened: it counts as finished.
        mac.settings.prepare(page: "general")
        aTurn()
        #expect(mac.settings.store.config.widgets.place == "Porto and")
        mac.settings.prepare(page: "widgets")
        let again = try control(NSTextField.self, "widgets.place", w)
        #expect(again.stringValue == "Porto and" && written(w) == nil)
        // Going through the pages with the arrow keys leaves the keyboard with their list.
        let root = try #require(w.contentView), list = try #require(Self.all(NSTableView.self, in: root).first)
        #expect(w.makeFirstResponder(list))
        list.selectRowIndexes([0], byExtendingSelection: false)
        mac.settings.refresh()
        #expect(list.selectedRow == 0 && w.firstResponder === list)
    }

    @Test func aFolderIsPickedAndNotTyped() throws {
        let (mac, w) = try following("tools")
        var answer: ((URL) -> Void)?
        var asked = 0
        mac.settings.pickFolder = { done in
            asked += 1
            answer = done
        }
        func menu() throws -> NSPopUpButton { try control(NSPopUpButton.self, "screenshots.folder", w) }
        func choose(_ i: Int) throws {
            let pop = try menu()
            pop.selectItem(at: i)
            pop.sendAction(pop.action, to: pop.target)
        }
        #expect(try menu().itemTitles == ["Pictures/Screenshots", "", "Choose a folder…"])
        // The window is open, or was left without picking: nothing changed, and the menu says so.
        try choose(2)
        #expect(asked == 1 && mac.settings.store.config.screenshots.folder.isEmpty)
        #expect(try menu().titleOfSelectedItem == "Pictures/Screenshots")
        answer?(URL(fileURLWithPath: "/Users/Shared/My shots", isDirectory: true))
        #expect(mac.settings.store.config.screenshots.folder == "/Users/Shared/My shots")
        #expect(try menu().titleOfSelectedItem == "My shots" && menu().toolTip == "/Users/Shared/My shots")
        mac.draw("tools", "settings/tools-folder")
        // And back to the usual one.
        try choose(0)
        #expect(mac.settings.store.config.screenshots.folder.isEmpty && asked == 1)
        #expect(try menu().numberOfItems == 3)
    }

    @Test func aMenuShowsAlsoWhatOnlyTheFileCanName() throws {
        let (mac, w) = try following("island", "theme = \"mine\"\n[general]\nfollow = \"fixed\"\nfixed_screen = \"gone\"\n[themes.mine]\ntint = \"#112233\"\n")
        let mine = try control(SwatchButton.self, "theme:mine", w)
        #expect(mine.words == "mine" && mine.state == .on)
        try control(SwatchButton.self, "theme:ocean", w).performClick(nil)
        #expect(mac.settings.store.config.theme == "ocean")
        #expect(try control(SwatchButton.self, "theme:ocean", w).state == .on && control(SwatchButton.self, "theme:mine", w).state == .off)
        mac.settings.prepare(page: "general")
        func screens() throws -> NSPopUpButton { try control(NSPopUpButton.self, "general.fixed_screen", w) }
        // macOS' number for a screen says nothing to the user; its name isn't known while it is away.
        #expect(try screens().titleOfSelectedItem == "A screen that isn't connected")
        mac.draw("general", "settings/general-screen-away")
        #expect(try control(NSPopUpButton.self, "general.follow", w).titleOfSelectedItem == "The one picked below")
        // The first is the main screen, then those there are.
        #expect(try screens().numberOfItems == NSScreen.screens.count + 2)
        try screens().selectItem(at: 0)
        try screens().sendAction(try screens().action, to: try screens().target)
        #expect(mac.settings.store.config.general.fixedScreen == nil && mac.settings.store.problems.isEmpty)
        #expect(try screens().titleOfSelectedItem == "The main screen")
    }

    @Test func aNumberIsTypedRefusedAndTakenOutAgain() throws {
        let (mac, w) = try following("widgets")
        func type(_ text: String) throws {
            #expect(w.makeFirstResponder(try control(NSTextField.self, "widgets.latitude", w)))
            let editor = try #require(w.firstResponder as? NSTextView)
            editor.insertText(text, replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
            #expect(w.makeFirstResponder(nil))
            aTurn()
        }
        func shown() throws -> String { try control(NSTextField.self, "widgets.latitude", w).stringValue }
        try type("38,72")
        #expect(try mac.settings.store.config.widgets.latitude == 38.72 && shown() == "38.72")
        for wrong in ["north", "120"] {
            try type(wrong)
            #expect(try mac.settings.store.config.widgets.latitude == 38.72 && shown() == "38.72", "it shows again what holds")
        }
        mac.draw("widgets", "settings/widgets")
        try type("")
        #expect(try mac.settings.store.config.widgets.latitude == nil && shown().isEmpty && mac.settings.store.problems.isEmpty)
    }

    @Test func theAIPageSwitchesWhatTheTabShows() throws {
        let (mac, w) = try following("ai")
        func press(_ id: String) throws { try control(SwitchButton.self, "assistant.\(id)", w).performClick(nil) }
        func tab() -> [String] { AILinks.tiles(mac.settings.store.config.ai) { _ in false }.map(\.name) }
        #expect(try control(SwitchButton.self, "assistant.claude", w).accessibilityLabel() == "Claude")
        mac.settings.prepare(page: "about")
        #expect(try control(NSButton.self, "action.open-data", w).accessibilityLabel() == "Show in Finder")
        mac.settings.prepare(page: "ai")
        try press("claude")
        #expect(tab().count == AILinks.all.count - 1 && !tab().contains("Claude"))
        #expect(try control(SwitchButton.self, "assistant.claude", w).state == .off)
        mac.draw("ai", "settings/ai")
        for link in AILinks.all where link.id != "claude" { try press(link.id) }
        #expect(tab().isEmpty, "none at all, not all again")
        try press("claude")
        #expect(tab() == ["Claude"])
    }

    @Test func aMutedAppIsShownByItsOwnNameAndHeardAgain() throws {
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        let long = "An app with a name that is far too long for one line of the Settings window, whichever language it is in"
        let (mac, w) = try following("notifications", "[notifications]\nmute = [\"Calendar\", \"\(long)\"]\n")
        func says(_ words: String) throws -> Bool {
            Self.all(NSTextField.self, in: try #require(w.contentView)).contains { $0.stringValue == words }
        }
        // (The word of the page list is translated, the app's name is not.)
        #expect(try says("Calendar") && says(tr("Muted apps")))
        mac.draw("notifications", "tr/settings-muted")
        #expect(try control(NSButton.self, "muted.Calendar", w).accessibilityLabel() == "\(tr("Unmute this app")): Calendar")
        try control(NSButton.self, "muted.Calendar", w).performClick(nil)
        #expect(try mac.settings.store.config.notifications.mute == [long] && !says("Calendar"))
        try control(NSButton.self, "muted.\(long)", w).performClick(nil)
        #expect(mac.settings.store.config.notifications.mute.isEmpty && mac.settings.store.problems.isEmpty)
        #expect(try says(tr("The bell beside an app in the Notifications tab mutes it.")))
    }

    @Test func aFieldThatIsOnlyLookedAtShowsWhatTheFileSaysNow() throws {
        let (mac, w) = try following("widgets")
        let place = try control(NSTextField.self, "widgets.place", w)
        #expect(w.makeFirstResponder(place))
        #expect(mac.settings.store.set(table: "widgets", key: "place", value: "\"Porto\""))
        #expect(written(w) == "widgets.place" && (w.firstResponder as? NSTextView)?.string == "Porto")
        // The window is closed on it: nothing else is written, and nothing goes round and round.
        let before = mac.settings.store.text
        mac.settings.close()
        for _ in 0..<3 { aTurn() }
        #expect(mac.settings.store.text == before)
    }

    /// The window is kept once it was made: closed, its rows are not laid out again at every change of the settings.
    @Test func aClosedWindowIsLeftAloneAndShowsWhatHoldsWhenItIsOpenedAgain() throws {
        let (mac, w) = try following("popups")
        let mic = try control(SwitchButton.self, "popups.mic", w)
        #expect(mic.state == .on)
        mac.settings.close()
        #expect(mac.settings.store.set(table: "popups", key: "mic", value: "false"))
        #expect(try control(SwitchButton.self, "popups.mic", w) === mic, "nothing was made anew")
        mac.settings.prepare()
        #expect(try control(SwitchButton.self, "popups.mic", w).state == .off)
        // Open again, it follows.
        #expect(mac.settings.store.set(table: "popups", key: "mic", value: "true"))
        #expect(try control(SwitchButton.self, "popups.mic", w).state == .on)
    }

    @Test func aSwitchAndASliderUsedWithTheKeyboardKeepIt() throws {
        let (mac, w) = try following("island")
        let shown = try control(SwitchButton.self, "island.hide_in_fullscreen", w)
        #expect(w.makeFirstResponder(shown))
        shown.performClick(nil)
        let now = try control(SwitchButton.self, "island.hide_in_fullscreen", w)
        #expect(now !== shown && w.firstResponder === now)
        #expect(now.state == shown.state && mac.settings.store.config.island.hideInFullscreen == (now.state == .on))
        let slider = try control(NSSlider.self, "island.expanded_w", w)
        #expect(w.makeFirstResponder(slider))
        slider.doubleValue = 700
        slider.sendAction(slider.action, to: slider.target)
        #expect(mac.settings.store.config.island.expandedW == 700)
        let next = try control(NSSlider.self, "island.expanded_w", w)
        #expect(next !== slider && w.firstResponder === next)
    }

    /// The pages in English, each in full: what the window shows only when it is scrolled is looked at too.
    @Test func everyPageFitsInEnglishToo() throws {
        let mac = Mac("[notifications]\nmute = [\"Mail\"]\n")
        for page in SettingsModel.pages() {
            mac.draw(page.id, "en/settings-\(page.id)")
            let root = try #require(mac.settings.window?.contentView)
            let whole = try #require(Self.all(FlippedView.self, in: root).first)
            let rep = try #require(whole.bitmapImageRepForCachingDisplay(in: whole.bounds))
            whole.cacheDisplay(in: whole.bounds, to: rep)
            if let image = rep.cgImage { Draw.save(image, "en/whole-\(page.id)") }
        }
    }

    @Test func everySliderWritesItsEndsAndSaysThemInFull() throws {
        for page in SettingsModel.pages() {
            let (mac, w) = try following(page.id)
            for row in page.rows {
                guard case .slider(let lo, let hi, _, _) = row.control, !SettingsModel.idle(Config(), notched: false).contains(row.id) else { continue }
                for end in [lo, hi] {
                    let slider = try control(NSSlider.self, row.id, w)
                    slider.doubleValue = end
                    slider.sendAction(slider.action, to: slider.target)
                    #expect(SettingsModel.values(mac.settings.store.config)[row.id] == .number(end), "\(row.id)")
                    let next = try control(NSSlider.self, row.id, w)
                    let words = try #require((next.superview as? NSStackView)?.views.last as? NSTextField)
                    #expect(next.doubleValue == end && words.intrinsicContentSize.width <= 56, "\(row.id): \(words.stringValue)")
                }
            }
            #expect(mac.settings.store.problems.isEmpty)
        }
    }

    @Test func anArrowKeyMovesEverySlider() throws {
        for page in SettingsModel.pages() {
            let (mac, w) = try following(page.id)
            for row in page.rows {
                guard case .slider = row.control, !SettingsModel.idle(Config(), notched: false).contains(row.id) else { continue }
                let before = SettingsModel.values(mac.settings.store.config)[row.id]
                let slider = try control(NSSlider.self, row.id, w)
                #expect(w.makeFirstResponder(slider))
                if slider.doubleValue < slider.maxValue { slider.moveRight(nil) } else { slider.moveLeft(nil) }
                #expect(SettingsModel.values(mac.settings.store.config)[row.id] != before, "\(row.id)")
            }
        }
    }

    /// Pressed, moved twice and let go. Only then is it written, once.
    @Test func whileASliderIsDraggedOnlyThePreviewFollows() throws {
        let (mac, w) = try following("island")
        try control(NSButton.self, "preview.closed", w).performClick(nil)
        let slider = try control(NSSlider.self, "island.expanded_w", w), preview = try #require(mac.settings.preview)
        var seen: [Double] = [], written = 0
        preview.told = { seen.append($0.island.expandedW) }
        mac.settings.store.onChange = { written += 1 }
        mac.settings.dragging = { true }
        for at in [660.0, 704, 798] {
            slider.doubleValue = at
            slider.sendAction(slider.action, to: slider.target)
        }
        #expect(seen == [660, 700, 800] && !preview.closed, "it opens to show it")
        #expect(written == 0 && mac.settings.store.config.island.expandedW == 660)
        #expect((slider.superview as? NSStackView)?.views.last.map { ($0 as? NSTextField)?.stringValue } == "800 pt")
        mac.settings.dragging = { false }
        slider.sendAction(slider.action, to: slider.target)
        #expect(written == 1 && mac.settings.store.config.island.expandedW == 800)
    }

    @Test func theSizesFoldAndGoBackToWhatTheyCameWith() throws {
        let (mac, w) = try following("island", "[island]\nexpanded_w = 900\nradius_expanded = 10\nopacity = 60\n")
        mac.settings.unfolded = false
        mac.settings.refresh()
        func there(_ id: String) -> Bool { Self.all(NSControl.self, in: w.contentView!).contains { $0.identifier?.rawValue == id } }
        #expect(!there("island.expanded_w") && there("island.opacity"))
        #expect(!there("fold.back"), "nothing to press while it is closed")
        let fold = try control(FoldButton.self, "fold", w)
        #expect(fold.accessibilityRole() == .disclosureTriangle && fold.accessibilityLabel() == "Fine tuning")
        fold.performClick(nil)
        #expect(there("island.expanded_w"))
        try control(NSButton.self, "fold.back", w).performClick(nil)
        let now = mac.settings.store.config.island, usual = IslandConfig()
        #expect(now.expandedW == usual.expandedW && now.radiusExpanded == usual.radiusExpanded && now.opacity == 60, "only what is in the box")
        #expect(!there("fold.back"), "all is as it came")
        try control(FoldButton.self, "fold", w).performClick(nil)
        #expect(!there("island.expanded_w"))
        // On a notch most sizes do nothing: they are not there, and it says why.
        mac.screen = Draw.notch
        mac.settings.unfolded = true
        mac.settings.refresh()
        #expect(there("island.expanded_w") && there("island.radius_collapsed") && !there("island.collapsed_w") && !there("island.slim_h"))
        func says(_ words: String) -> Bool { Self.all(NSTextField.self, in: w.contentView!).contains { $0.stringValue.contains(words) } }
        #expect(says("the notch of this Mac decides them"))
        mac.draw("island", "settings/island-notch")
    }

    @Test func thePreviewIsTheIslandAsItIsSet() throws {
        let (mac, w) = try following("island")
        func shot(_ name: String) throws -> CGImage {
            let view = try #require(mac.settings.preview)
            try #require(w.contentView).layoutSubtreeIfNeeded()
            let rep = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: rep)
            let image = try #require(rep.cgImage)
            Draw.save(image, "settings/preview-\(name)")
            return image
        }
        var seen: [Data] = []
        func look(_ name: String, _ id: String, _ value: SettingValue, closed: Bool) throws {
            #expect(mac.settings.apply(id, value) && mac.settings.previewsClosed == closed, "\(name)")
            let data = try #require(try shot(name).dataProvider?.data as Data?)
            #expect(!seen.contains(data), "\(name) looks like one before")
            seen.append(data)
        }
        for screen in [mac.screen, Draw.notch] {
            mac.screen = screen
            let on = screen.hasNotch ? "notch" : "plain"
            try look("\(on)-wide", "island.expanded_w", .number(screen.hasNotch ? 760 : 800), closed: false)
            try look("\(on)-rose", "theme", .string("rose"), closed: false)
            try look("\(on)-clock", "island.idle", .string("clock"), closed: true)
            try look("\(on)-pill", "island.idle", .string("pill"), closed: true)
            try look("\(on)-floating", "island.shape", .string("floating"), closed: true)
            for (id, value) in [("island.shape", "auto"), ("theme", "petrol"), ("island.idle", "auto")] { mac.settings.apply(id, .string(value)) }
        }
        // "Automatic" is the thin line where macOS doesn't let Condu see the menu bar's icons: then no clock shows here either.
        mac.screen = Draw.notch
        try control(NSButton.self, "preview.closed", w).performClick(nil)
        let clock = try shot("notch-auto").dataProvider?.data as Data?
        mac.settings.resting = { $0.idle.resolved(seesIcons: false) }
        mac.settings.refresh()
        #expect(try shot("notch-auto-line").dataProvider?.data as Data? != clock)
        mac.settings.apply("island.idle", .string("line"))
        let line = try shot("notch-line").dataProvider?.data as Data?
        mac.settings.apply("island.idle", .string("auto"))
        #expect(try shot("notch-auto-again").dataProvider?.data as Data? == line)
        try control(NSButton.self, "preview.open", w).performClick(nil)
        #expect(!mac.settings.previewsClosed && mac.settings.store.text.contains("shape = \"auto\""))
        #expect(try control(NSButton.self, "preview.open", w).state == .on && control(NSButton.self, "preview.closed", w).state == .off)
    }

    /// Pressed, not written: what can't be one is said, and the old one holds until there is a new one.
    @Test func aKeyIsChangedByPressingIt() throws {
        let (mac, w) = try following("keys")
        var held: [Bool] = [], taken: Set<String> = []
        mac.settings.onRecording = { held.append($0) }
        mac.settings.freeKey = { !taken.contains($0) }
        func says(_ words: String) -> Bool { Self.all(NSTextField.self, in: w.contentView!).contains { $0.stringValue == words } }
        func caps() -> [String] { Self.all(KeyCap.self, in: w.contentView!).compactMap { $0.accessibilityValue() as? String } }
        func change() throws { try control(NSButton.self, "search.hotkey.change", w).performClick(nil) }
        var hotkey: String { mac.settings.store.config.search.hotkey }
        #expect(try caps().prefix(5) == ["⌥", "Space", "⌃", "⇧", "4"] && control(NSButton.self, "search.hotkey.change", w).accessibilityLabel() == "Change: Search")
        mac.settings.pressed(49, .command)
        #expect(hotkey == "alt+space", "nobody waits for one")
        try change()
        #expect(mac.settings.recording == "search.hotkey" && held == [true] && caps().first == "Press the new keys, or ⌫ for none")
        #expect(says("If nothing happens, macOS or another app has these keys."))
        mac.draw("keys", "settings/keys-waiting")
        // K: alone, with ⇧, with ⌘ alone; an arrow; Condu's other key; one that something else has.
        taken = ["ctrl+alt+k"]
        for (key, flags, why) in [(40, [], "Hold ⌃, ⌥ or ⌘ with it."), (40, .shift, "Hold ⌃, ⌥ or ⌘ with it."), (40, .command, "⌘ alone belongs to the apps. Hold ⌃, ⌥ or ⇧ as well."),
                                  (126, .option, "That key can't be used."), (21, [.control, .shift], "⌃⇧4 is Condu's other key already."),
                                  (40, [.control, .option], "⌃⌥K can't be used: something else has it.")] as [(UInt16, NSEvent.ModifierFlags, String)] {
            mac.settings.pressed(key, flags)
            #expect(says(why) && mac.settings.recording != nil && hotkey == "alt+space", "\(why)")
        }
        mac.draw("keys", "settings/keys-refused")
        mac.settings.pressed(40, [.command, .shift])
        #expect(hotkey == "shift+cmd+k" && mac.settings.recording == nil && held == [true, false] && caps().prefix(3) == ["⇧", "⌘", "K"])
        // Esc and "Cancel" leave it, ⌫ takes it away.
        try change()
        mac.settings.pressed(53, [])
        try change()
        try change()
        #expect(hotkey == "shift+cmd+k" && held == [true, false, true, false, true, false])
        try change()
        mac.settings.pressed(51, [])
        #expect(hotkey.isEmpty && says("None") && mac.settings.store.problems.isEmpty)
        // Whatever ends the waiting gives Condu its keys back: another page, another window, the window closed.
        for end in [{ mac.settings.prepare(page: "general") }, { mac.settings.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification)) }, { mac.settings.close() }] {
            mac.settings.prepare(page: "keys")
            try change()
            #expect(held.last == true)
            end()
            #expect(mac.settings.recording == nil && held.last == false)
        }
        // The same key stands on its tab's page.
        mac.settings.prepare(page: "search")
        mac.draw("search", "settings/search")
        #expect(try control(NSButton.self, "search.hotkey.change", w).isEnabled)
    }

    @Test func allSettingsGoBackAndTheOldOnesAreKept() throws {
        let before = "theme = \"rose\"  # mine\n[clipboard]\nmax_items = 900\nenabled = false\n[island]\nexpanded_w = 900\n[widgets]\nplace = \"Porto\"\n"
        let (mac, w) = try following("about", before)
        let store = mac.settings.store, folder = mac.host.gate.dataDir
        func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".toml") }.sorted() }
        func press(_ id: String) throws { try control(NSButton.self, id, w).performClick(nil) }
        try press("action.defaults")
        #expect(mac.settings.asking && store.text == before, "it asks first")
        mac.draw("about", "settings/about-asks")
        try press("defaults.no")
        #expect(try !mac.settings.asking && store.text == before && files() == ["config.toml"])
        try press("action.defaults")
        try press("defaults.yes")
        #expect(store.config.theme == "petrol" && store.config.island.expandedW == 660 && store.config.widgets.place.isEmpty && store.problems.isEmpty)
        #expect(store.config.clipboard.maxItems == 900 && !store.config.clipboard.enabled, "with less room its history would be cut")
        #expect(try files() == ["config before.toml", "config.toml"] && String(contentsOf: folder.appendingPathComponent("config before.toml"), encoding: .utf8) == before)
        mac.draw("about", "settings/about-done")
        #expect(Self.all(NSTextField.self, in: w.contentView!).contains { $0.stringValue == "The settings until now are in config before.toml." })
        // A second time: nothing that was kept is written over. And a file that can't be read is mended.
        try mac.host.gate.write(Data("[island\n".utf8), to: store.url)
        store.reload()
        #expect(store.stuck && store.reset() == "config before 2.toml" && !store.stuck)
        #expect(try String(contentsOf: folder.appendingPathComponent("config before.toml"), encoding: .utf8) == before)
        // Where the old ones can't be kept nothing changes.
        #expect(store.set(table: "", key: "theme", value: "\"rose\""))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
        #expect(store.reset() == nil && store.config.theme == "rose" && store.shut)
    }

    /// While the list has the keyboard AppKit calls its open line "emphasized", and paints the signs in it white (seen on 1 January 2027).
    @Test func theOpenPageKeepsItsColoursWhileTheListHasTheKeyboard() throws {
        let (_, w) = try following("island")
        let root = try #require(w.contentView), list = try #require(Self.all(NSTableView.self, in: root).first)
        let row = try #require(list.rowView(atRow: 1, makeIfNecessary: true)), cell = try #require(row.subviews.lazy.compactMap { $0 as? PageCell }.first)
        row.isEmphasized = true
        #expect(row.isSelected && row.interiorBackgroundStyle == .normal && cell.backgroundStyle == .normal)
        let sign = try #require(Self.all(NSImageView.self, in: cell).first)
        #expect(sign.contentTintColor == SettingsLook.pickedSign && sign.cell?.backgroundStyle == .normal)
    }

    /// The island's row of signs, also those it doesn't show; each opens the settings of its tab.
    @Test func eachTabIsOneClickAway() throws {
        let (mac, w) = try following("tabs", "panels = [\"notes\", \"music\"]\n")
        let root = try #require(w.contentView), list = try #require(Self.all(NSTableView.self, in: root).first)
        func signs() -> [SignButton] { Self.all(SignButton.self, in: root) }
        #expect(signs().count == PanelID.allCases.count && signs().first { $0.state == .on }?.accessibilityLabel() == "Music")
        #expect(signs().firstIndex { $0.accessibilityLabel() == "Notes" }! < signs().firstIndex { $0.accessibilityLabel() == "Music" }!, "in the order of the island")
        for tab in PanelID.allCases {
            try control(SignButton.self, "sign.\(tab.rawValue)", w).performClick(nil)
            #expect(mac.settings.page == tab.rawValue && list.selectedRow == 2)
            let shown = try control(SwitchButton.self, "tabs.\(tab.rawValue)", w)
            #expect((shown.state == .on) == [.notes, .music].contains(tab) && shown.accessibilityLabel() == "Show in the island")
        }
        // Switched on, it joins the island.
        try control(SignButton.self, "sign.todo", w).performClick(nil)
        try control(SwitchButton.self, "tabs.todo", w).performClick(nil)
        #expect(Set(mac.settings.store.config.panelOrder) == [.notes, .music, .todo])
        // Away and back through the list: the tab looked at last.
        list.selectRowIndexes([0], byExtendingSelection: false)
        #expect(mac.settings.page == "general")
        list.selectRowIndexes([2], byExtendingSelection: false)
        #expect(mac.settings.page == "todo")
    }

    /// What draws itself is still what it is to the keyboard and to VoiceOver.
    @Test func whatIsDrawnHereIsStillAButtonAMenuAndASwitch() throws {
        let (_, w) = try following("popups")
        let s = try control(SwitchButton.self, "popups.mic", w)
        #expect(s.accessibilityRole() == .checkBox && s.accessibilitySubrole() == .switch && s.acceptsFirstResponder && s.accessibilityLabel() == "Microphone")
        #expect("\(s.accessibilityValue() ?? "")" == "1")
        let (_, island) = try following("island")
        let swatch = try control(SwatchButton.self, "theme:petrol", island)
        #expect(swatch.accessibilityRole() == .radioButton && swatch.accessibilityLabel() == "Petrol")
        #expect(try control(NSPopUpButton.self, "island.idle", island).cell?.accessibilityRole() == .popUpButton)
        #expect(try control(NSSlider.self, "island.opacity", island).cell?.accessibilityRole() == .slider)
        // The names under the colours fit in every language, a little smaller where they are long.
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        for (lang, lines) in Languages.all {
            I18n.shared.use(lang, entries: lines)
            for page in SettingsModel.pages() where page.tab == nil {
                #expect((tr(page.title) as NSString).size(withAttributes: [.font: PageCell.lettering(true)]).width <= PageCell.room, "\(lang): \(tr(page.title))")
            }
            for set in Theme.builtins() {
                let words = tr(set.name.prefix(1).uppercased() + set.name.dropFirst()), b = SwatchButton(words, set.theme, on: true)
                #expect((words as NSString).size(withAttributes: [.font: b.lettering]).width <= b.size.width, "\(lang): \(words)")
            }
        }
    }

    @Test func anotherPageStartsAtItsTop() throws {
        let (mac, w) = try following("island")
        let root = try #require(w.contentView)
        let page = try #require(Self.all(NSScrollView.self, in: root).first { $0.documentView is FlippedView })
        root.layoutSubtreeIfNeeded()
        page.contentView.scroll(to: NSPoint(x: 0, y: 200))
        #expect(page.contentView.bounds.minY == 200)
        // A change leaves it where it is.
        #expect(mac.settings.store.set(table: "island", key: "music_line", value: "true"))
        root.layoutSubtreeIfNeeded()
        #expect(page.contentView.bounds.minY == 200)
        mac.settings.prepare(page: "popups")
        root.layoutSubtreeIfNeeded()
        #expect(page.contentView.bounds.minY == 0)
    }

    @Test func aScrollBarStandsOnlyWhereThereIsSomethingToScroll() throws {
        let mac = Mac()
        mac.settings.prepare(page: "todo")
        let root = try #require(mac.settings.window?.contentView)
        let views = Self.all(NSScrollView.self, in: root)
        func bars(_ page: String) -> [Bool] {
            mac.settings.prepare(page: page)
            // As macOS has it with a mouse: the bars don't float, they take their own strip.
            for v in views { v.scrollerStyle = .legacy }
            root.layoutSubtreeIfNeeded()
            for v in views { v.tile() }
            return views.map { !($0.verticalScroller?.isHidden ?? true) }
        }
        #expect(bars("todo") == [false, false], "the list of pages and a short page need none")
        #expect(bars("island") == [false, true], "a long page does")
    }

    @Test func nothingIsTakenFromUnderThePointer() throws {
        let (mac, w) = try following("popups")
        let slider = try control(NSSlider.self, "popups.duration_ms", w)
        // As while the slider is dragged or a menu is open: the file changes, and a permission is given.
        RunLoop.main.perform(inModes: [.eventTracking]) {
            MainActor.assumeIsolated {
                mac.states[.accessibility] = .allowed
                mac.settings.lookAtPermissions()
                mac.settings.store.set(table: "popups", key: "mic", value: "false")
            }
        }
        aTurn(.eventTracking)
        #expect(!mac.settings.store.config.popups.mic && slider.window === w && mac.changes == 0)
        // It is let go.
        aTurn()
        let mic = try control(SwitchButton.self, "popups.mic", w)
        #expect(slider.window == nil && mic.state == .off)
        #expect(mac.settings.needs["popups.caps_lock"]?.mark == .good)
    }

    @Test func whileTheFileIsBrokenEveryPageSaysSoAndNoControlShowsWhatIsNotSo() throws {
        let (mac, w) = try following("popups", "[popups]\nmic = true\n")
        func says(_ words: String) -> Bool {
            Self.all(NSTextField.self, in: w.contentView!).contains { $0.stringValue.contains(words) }
        }
        #expect(!says("can't be read as it is"))
        try mac.host.gate.write(Data("[popups\nmic = true\n".utf8), to: mac.host.gate.dataDir.appendingPathComponent("config.toml"))
        // Pressed before anybody has noticed.
        let mic = try control(SwitchButton.self, "popups.mic", w)
        mic.state = .off
        mic.sendAction(mic.action, to: mic.target)
        #expect(try control(SwitchButton.self, "popups.mic", w).state == .on, "it shows again what holds")
        #expect(says("can't be read as it is") && says("line 1"))
        #expect(!mac.settings.apply("general.start_at_login", .bool(true)))
        mac.draw("general", "settings-broken-file")
        try mac.host.gate.write(Data("[popups]\nmic = true\n".utf8), to: mac.host.gate.dataDir.appendingPathComponent("config.toml"))
        #expect(mac.settings.apply("popups.mic", .bool(false)) && !says("can't be read as it is"))
        // One that can be read and not written: no switch turns back without a word.
        let folder = mac.host.gate.dataDir.path, fm = FileManager.default
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        #expect(!mac.settings.apply("popups.mic", .bool(true)) && says("config.toml can't be written to"))
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        #expect(mac.settings.apply("popups.mic", .bool(true)))
        mac.settings.refresh()
        #expect(!says("can't be written to"))
    }

    /// Nothing is told to macOS: `tell` stands in for it.
    @Test func startingAtLoginFollowsTheFileAndGoesBackWhenMacOSRefuses() throws {
        let (mac, w) = try following("general")
        let store = mac.settings.store
        var told: [Bool] = [], refuses = false
        AppServices.login = nil
        defer { AppServices.login = nil }
        func sync() {
            AppServices.syncLogin(store.config.general.startAtLogin, tell: {
                told.append($0)
                return !refuses
            }, putBack: { store.set(table: "general", key: "start_at_login", value: ConfigEdit.literal($0)) })
        }
        // In the order the app does it.
        store.onChange = { [weak mac] in
            sync()
            mac?.settings.refresh()
        }
        func edit(_ text: String) throws {
            try mac.host.gate.write(Data(text.utf8), to: store.url)
            if store.reload() { store.onChange?() }
        }
        sync()
        #expect(told.isEmpty, "nothing at the start")
        try edit("[general]\nstart_at_login = true\n")
        #expect(told == [true])
        try edit("[general]\nstart_at_login = true\nshow_menu_icon = false\n")
        #expect(told == [true], "that didn't change")
        // From the window it goes the same way.
        try control(SwitchButton.self, "general.start_at_login", w).performClick(nil)
        #expect(told == [true, false] && !store.config.general.startAtLogin)
        // macOS says no: asked once, and both the file and the switch go back.
        refuses = true
        try control(SwitchButton.self, "general.start_at_login", w).performClick(nil)
        #expect(told == [true, false, true] && !store.config.general.startAtLogin)
        #expect(try control(SwitchButton.self, "general.start_at_login", w).state == .off)
        try edit("[general]\nstart_at_login = true\n")
        #expect(told == [true, false, true, true] && store.text == "[general]\nstart_at_login = false\n")
    }

    @Test func onAnOlderMacStartingAtLoginIsSwitchedOffOnlyWhenItsFileIsGone() throws {
        let host = FakeHost(), gate = host.gate, files = FileManager.default
        defer { withExtendedLifetime(host) {} }
        let folder = gate.launchAgent.deletingLastPathComponent()
        #expect(LoginItem.setAgent(false, gate: gate), "no file: it is off already")
        #expect(LoginItem.setAgent(true, gate: gate) && files.fileExists(atPath: gate.launchAgent.path))
        // What launchd reads: which program, and that it is started at login.
        let plist = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: gate.launchAgent), format: nil) as? [String: Any])
        #expect(Set(plist.keys) == ["Label", "ProgramArguments", "RunAtLoad", "ProcessType"])
        #expect(plist["Label"] as? String == FileGate.bundleID && plist["RunAtLoad"] as? Bool == true)
        #expect(plist["ProgramArguments"] as? [String] == Bundle.main.executableURL.map { [$0.path] } && plist["ProcessType"] as? String == "Interactive")
        // Another copy of Condu had written it, and is gone: the one that runs takes its place.
        try gate.write(PropertyListSerialization.data(fromPropertyList: ["ProgramArguments": ["/gone/Condu"]], format: .xml, options: 0), to: gate.launchAgent)
        LoginItem.renewAgent(gate: gate)
        let renewed = try PropertyListSerialization.propertyList(from: Data(contentsOf: gate.launchAgent), format: nil) as? [String: Any]
        #expect(renewed?["ProgramArguments"] as? [String] == plist["ProgramArguments"] as? [String])
        // A folder nothing can be taken out of.
        try files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        #expect(!LoginItem.setAgent(false, gate: gate) && files.fileExists(atPath: gate.launchAgent.path))
        try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        #expect(LoginItem.setAgent(false, gate: gate) && !files.fileExists(atPath: gate.launchAgent.path))
        LoginItem.renewAgent(gate: gate)
        #expect(!files.fileExists(atPath: gate.launchAgent.path), "switched off, it stays off")
    }

    /// (That each word has its line is looked at wherever one is asked for: `Languages`.)
    @Test func everyPageFitsInEveryLanguage() {
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        let mac = Mac("[popups]\nwifi = true\n")
        mac.states = [.accessibility: .refused, .fullDisk: .refused, .location: .unasked, .bluetooth: .refused]
        for (lang, lines) in Languages.all {
            I18n.shared.use(lang, entries: lines)
            mac.settings.refresh()
            for page in SettingsModel.pages() { mac.draw(page.id, "\(lang.rawValue)/settings-\(page.id)", picture: Draw.shooting) }
        }
    }
}

/// config.toml on disk, without a window: what is used of it, and when it is written.
@Suite struct ConfigStoreTests {
    let host = FakeHost()
    var url: URL { host.gate.dataDir.appendingPathComponent("config.toml") }

    func write(_ bytes: Data) throws { try host.gate.write(bytes, to: url) }

    /// A letter saved as Windows-1254, as an old editor does: no UTF-8.
    static let windows = Data("[widgets]\nplace = \"Mu".utf8) + Data([0xF0]) + Data("la\"\n".utf8)

    @Test(arguments: [windows, Data("[clipboard]\nenabled = false\n[notifications\n".utf8)])
    func aBrokenFileChangesNothingAndIsNotWrittenOver(_ broken: Data) throws {
        try write(Data("[clipboard]\nenabled = false\n[notifications]\nmute = [\"Mail\"]\n".utf8))
        let store = ConfigStore(gate: host.gate)
        var told = 0
        store.onChange = { told += 1 }
        #expect(!store.config.clipboard.enabled && !store.stuck)

        try write(broken)
        #expect(store.reload(), "Settings has something new to say")
        #expect(store.stuck && store.problems.count == 1)
        #expect(!store.config.clipboard.enabled && store.config.notifications.mute == ["Mail"], "what was running stays")
        #expect(!store.set(table: "music", key: "lyrics", value: "true"))
        #expect(try Data(contentsOf: url) == broken)

        // Mended, everything goes on by itself.
        try write(Data("[clipboard]\nenabled = false\nmax_items = 50\n".utf8))
        #expect(store.reload())
        #expect(!store.stuck && store.problems.isEmpty)
        #expect(store.config.clipboard.maxItems == 50 && store.config.notifications.mute.isEmpty)
        #expect(store.set(table: "music", key: "lyrics", value: "true") && store.config.music.lyrics && told == 1)
    }

    @Test func aFileBrokenAMomentAgoIsNotWrittenOverEither() throws {
        try write(Data("[music]\nplayer = \"spotify\"\n".utf8))
        let store = ConfigStore(gate: host.gate)
        var told = 0
        store.onChange = { told += 1 }
        // Saved, but the store has not read it yet.
        try write(ConfigStoreTests.windows)
        #expect(!store.set(table: "music", key: "lyrics", value: "true"))
        #expect(try Data(contentsOf: url) == ConfigStoreTests.windows)
        #expect(store.stuck && store.config.music.player == "spotify" && told == 1)
    }

    /// Some editors write a new file and move it over the old one, some (nano) write into the one that is there.
    @Test func itIsNoticedHoweverAnEditorSaves() throws {
        try write(Data("[music]\nlyrics = true\n".utf8))
        let store = ConfigStore(gate: host.gate)
        DispatchQueue.main.sync { store.watch() }
        defer { DispatchQueue.main.sync { store.stop() } }
        func lyrics(_ wanted: Bool) -> Bool {
            (0..<40).contains { _ in
                Thread.sleep(forTimeInterval: 0.05)
                return DispatchQueue.main.sync { store.config.music.lyrics == wanted }
            }
        }
        func into(_ text: String) throws {
            let file = try FileHandle(forWritingTo: url)
            try file.truncate(atOffset: 0)
            file.write(Data(text.utf8))
            try file.close()
        }
        try into("[music]\nlyrics = false\n")
        #expect(lyrics(false), "written into")
        try write(Data("[music]\nlyrics = true\n".utf8))
        #expect(lyrics(true), "moved over it")
        try into("[music]\nlyrics = false\n")
        #expect(lyrics(false), "written into the new one")
    }

    @Test func brokenFromTheStartMeansTheDefaultsWithoutAClipboardHistoryAndNothingIsWritten() throws {
        try write(ConfigStoreTests.windows)
        let store = ConfigStore(gate: host.gate)
        // How much is to be kept isn't known either: the next copy would cut a longer history down to the default.
        var wanted = Config()
        wanted.clipboard.enabled = false
        #expect(store.stuck && store.config == wanted)
        #expect(!store.set(table: "music", key: "lyrics", value: "true"))
        #expect(try Data(contentsOf: url) == ConfigStoreTests.windows)
    }

    @Test func aMissingFileIsMadeAndOneWrongValueIsNoTrouble() throws {
        let store = ConfigStore(gate: host.gate)
        #expect(!store.stuck && store.config == Config())
        try host.gate.remove(url)
        store.reload()
        #expect(!store.stuck && store.problems.isEmpty)
        #expect(store.set(table: "music", key: "lyrics", value: "true"))
        #expect(try String(contentsOf: url, encoding: .utf8) == "[music]\nlyrics = true\n")

        try write(Data("[island]\nexpanded_w = \"wide\"\n[music]\nlyrics = true\n".utf8))
        store.reload()
        #expect(!store.stuck && store.problems.count == 1 && store.config.island.expandedW == 660 && store.config.music.lyrics)
        #expect(store.set(table: "music", key: "player", value: "\"music\""))
    }

    @Test func aFolderThatTakesNoFileIsKnownUntilItTakesOneAgain() throws {
        let store = ConfigStore(gate: host.gate)
        let folder = host.gate.dataDir.path, fm = FileManager.default
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        #expect(!store.set(table: "music", key: "lyrics", value: "true") && store.shut && !store.stuck && !store.config.music.lyrics)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        #expect(store.set(table: "music", key: "lyrics", value: "true") && !store.shut)
        // A value that is refused is another matter.
        #expect(!store.set(table: "island", key: "idle", value: "\"nonsense\"") && !store.shut)
    }

    /// One harmless problem before, one that spoils the whole file after: the same number, not the same trouble.
    @Test func whatWouldSpoilTheFileIsNotWrittenThoughItHasAProblemAlready() throws {
        let text = Data("bogus = 1\nisland.idle = \"clock\"\n".utf8)
        try write(text)
        let store = ConfigStore(gate: host.gate)
        #expect(!store.stuck && store.problems.count == 1)
        #expect(!store.set(table: "island", key: "idle", value: "\"hidden\""))
        #expect(try Data(contentsOf: url) == text)
        #expect(!store.stuck)
    }

    @Test func aFileThatStartsWithAByteOrderMarkIsReadLikeAnyOther() throws {
        try write(Data([0xEF, 0xBB, 0xBF]) + Data("theme = \"black\"\n".utf8))
        let store = ConfigStore(gate: host.gate)
        #expect(store.config.theme == "black" && store.problems.isEmpty)
    }
}
