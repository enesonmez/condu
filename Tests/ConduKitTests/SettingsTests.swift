// The Settings window, built and drawn without being shown: what it says about
// macOS' permissions, and that every word of it has a Turkish line.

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
        let settings: SettingsController

        init(_ config: String = "") {
            _ = NSApplication.shared
            if !config.isEmpty { try? host.gate.write(Data(config.utf8), to: host.gate.dataDir.appendingPathComponent("config.toml")) }
            settings = SettingsController(store: ConfigStore(gate: host.gate))
            settings.permission = { [weak self] in self?.states[$0] ?? .unknown }
            settings.onPermission = { [weak self] in self?.pressed.append($0) }
            settings.onPermissionsChanged = { [weak self] in self?.changes += 1 }
        }

        /// The page as it stands in the window, as a picture too.
        func draw(_ page: String, _ name: String) {
            settings.prepare(page: page)
            guard let root = settings.window?.contentView else {
                Issue.record("no window")
                return
            }
            root.layoutSubtreeIfNeeded()
            guard let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds) else {
                Issue.record("no picture")
                return
            }
            root.cacheDisplay(in: root.bounds, to: rep)
            if let image = rep.cgImage {
                #expect(Draw.colours(image) > 3, "\(name): nothing was drawn")
                Draw.save(image, name)
            }
            // No line is wider than its page, and none is cut off.
            for text in SettingsWindowTests.all(NSTextField.self, in: root) where !text.isEditable && text.superview is NSStackView {
                let frame = text.convert(text.bounds, to: root)
                #expect(frame.maxX <= root.bounds.maxX - 20, "\(name): \"\(text.stringValue)\" leaves the window")
            }
            for b in SettingsWindowTests.all(NSButton.self, in: root) where b.identifier != nil {
                let frame = b.convert(b.bounds, to: root)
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
            (0..<list.numberOfRows).compactMap { (list.view(atColumn: 0, row: $0, makeIfNecessary: true)?.subviews.last as? NSTextField)?.stringValue }
        }
        #expect(names() == SettingsModel.pages().map(\.title) && mac.settings.window?.title == "Condu Settings")
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        mac.settings.refresh()
        #expect(names().first == "Genel" && names() == SettingsModel.pages().map { tr($0.title) })
        #expect(mac.settings.window?.title == tr("Condu Settings") && tr("Condu Settings") != "Condu Settings")
        // And the page on view stays.
        #expect(list.selectedRow == SettingsModel.pages().firstIndex { $0.id == "popups" } && mac.settings.needs["popups.caps_lock"] != nil)
    }

    @Test func inTurkishEveryWordIsThereAndFits() throws {
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        let mac = Mac("[popups]\nwifi = true\n")
        mac.states = [.accessibility: .refused, .fullDisk: .refused, .location: .unasked, .bluetooth: .refused]
        for page in SettingsModel.pages() { mac.draw(page.id, "tr/settings-\(page.id)") }

        // Every text of the window has a line of its own in the file, also one that reads the same in both languages.
        let file = try String(contentsOf: #require(AppResources.url("lang")).appendingPathComponent("tr.txt"), encoding: .utf8)
        let there = Set(file.split(separator: "\n").compactMap { $0.split(separator: "\t").first.map(String.init) })
        var words = SettingsModel.pages().map(\.title)
        for row in SettingsModel.pages().flatMap(\.rows) {
            words += [row.label, row.detail, row.needs?.adds ?? ""]
            switch row.control {
            case .choice(let choices) where row.id != "general.language" && row.id != "theme": words += choices.map(\.label)
            case .button(let title): words.append(title)
            default: break
            }
        }
        for word in words where !word.isEmpty && word != "config.toml" { #expect(there.contains(word), "no Turkish for \"\(word)\"") }
    }
}
