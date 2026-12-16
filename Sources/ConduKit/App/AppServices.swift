// What runs for the whole app rather than for one tab: popups from the Mac
// (volume, Caps Lock…), the keys that work in every app, updates.

import AppKit
import ConduCore

public enum AppServices {
    /// Called once the island is up.
    static func start(_ app: ConduApp) {
        syncHotkeys(app)
    }

    static func configChanged(_ app: ConduApp) {
        syncHotkeys(app)
    }

    static func stop() {
        Hotkeys.shared.removeAll()
    }

    /// What the keys that work in every app do.
    static func hotkey(_ name: String, _ app: ConduApp) {
        switch name {
        case "search": app.island.toggle(.search)
        default: break
        }
    }

    private static var hotkeys: [String: String] = [:]

    private static func syncHotkeys(_ app: ConduApp) {
        // The tests' Condu takes no key from the user's own apps.
        guard app.options.e2eSocket == nil else { return }
        let cfg = app.store.config
        let wanted = ["search": cfg.panelOrder.contains(.search) ? cfg.search.hotkey : ""]
        for (name, combo) in wanted where hotkeys[name] != combo {
            hotkeys[name] = combo
            Hotkeys.shared.set(name, combo) { [weak app] in
                guard let app = app else { return }
                hotkey(name, app)
            }
        }
    }

    /// A button in Settings that the app itself doesn't know.
    static func settingsAction(_ key: String, _ app: ConduApp) {}

    /// Commands of the end-to-end tests for what is started here.
    static func e2e(_ args: [String: Any], _ app: ConduApp) -> [String: Any] {
        if let name = args["hotkey"] as? String {
            hotkey(name, app)
            app.island.finishAnimation()
            return ["keyboard": app.island.canvas.hasKeyboard]
        }
        return ["ok": false, "error": "no such service"]
    }
}
