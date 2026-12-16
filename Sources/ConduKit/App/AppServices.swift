// What runs for the whole app rather than for one tab: popups from the Mac
// (volume, Caps Lock…), the keys that work in every app, updates.

import AppKit
import ConduCore

public enum AppServices {
    /// Called once the island is up.
    static func start(_ app: ConduApp) {}

    /// A button in Settings that the app itself doesn't know.
    static func settingsAction(_ key: String, _ app: ConduApp) {}

    /// Commands of the end-to-end tests for what is started here.
    static func e2e(_ args: [String: Any], _ app: ConduApp) -> [String: Any] {
        ["ok": false, "error": "no such service"]
    }
}
