// Starting with the Mac. From macOS 13 that is a switch macOS itself keeps
// (and shows under Login Items); on 11 and 12 it is a launch agent in the
// user's own Library, written through FileGate like every other file.
//
// Both keep the place of the copy that was switched on. When that one is gone,
// macOS starts nothing and says nothing, so Condu tells its place at every start.

import Foundation
import ServiceManagement
import ConduCore

public enum LoginItem {
    /// Switches it on or off; false when macOS said no.
    public static func set(_ on: Bool) -> Bool {
        if #available(macOS 13.0, *) {
            do {
                if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                return true
            } catch {
                Log.debug("login item: \(error.localizedDescription)")
                // Already as wanted counts as done.
                return (SMAppService.mainApp.status == .enabled) == on
            }
        }
        return setAgent(on, gate: .shared)
    }

    /// Has macOS start this copy from now on, if it starts Condu at all: who switched it off in System Settings is left alone.
    public static func renew() {
        guard #available(macOS 13.0, *) else { return renewAgent(gate: .shared) }
        if SMAppService.mainApp.status == .enabled { _ = set(true) }
    }

    static func renewAgent(gate: FileGate) {
        if FileManager.default.fileExists(atPath: gate.launchAgent.path) { _ = setAgent(true, gate: gate) }
    }

    /// As macOS 11 and 12 need it. (Internal, for the tests.)
    static func setAgent(_ on: Bool, gate: FileGate) -> Bool {
        // One that isn't there counts as removed.
        guard on else { return (try? gate.remove(gate.launchAgent)) != nil }
        guard let exe = Bundle.main.executableURL else { return false }
        let plist: [String: Any] = [
            "Label": FileGate.bundleID,
            "ProgramArguments": [exe.path],
            "RunAtLoad": true,
            "ProcessType": "Interactive",
        ]
        guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else { return false }
        return (try? gate.write(data, to: gate.launchAgent)) != nil
    }
}
