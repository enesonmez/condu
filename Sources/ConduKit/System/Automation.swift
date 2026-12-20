// Whether Condu may send Apple events to another app (macOS' Automation
// permission), found out without macOS asking, or with: `asking` waits for
// the user's answer, so never on the main thread and only after a click.
// The app has to be running for macOS to say anything.

import AppKit
import ConduCore

enum Automation {
    /// macOS' number for "this app may not send Apple events to that one".
    static let notPermitted = -1743
    /// And for "the user would have to be asked first".
    private static let wouldAsk = -1744

    static func look(_ bundleID: String, asking: Bool) -> Permission {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty else { return .unknown }
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let address = target.aeDesc else { return .unknown }
        let status = AEDeterminePermissionToAutomateTarget(address, AEEventClass(typeWildCard), AEEventID(typeWildCard), asking)
        switch Int(status) {
        case 0: return .allowed
        case notPermitted: return .refused
        case wouldAsk: return .unasked
        default: return .unknown
        }
    }
}
