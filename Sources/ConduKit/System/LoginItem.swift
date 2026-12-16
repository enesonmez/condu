// Starting with the Mac. From macOS 13 that is a switch macOS itself keeps
// (and shows under Login Items); on 11 and 12 it is a launch agent in the
// user's own Library, written through FileGate like every other file.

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
        let gate = FileGate.shared
        guard on else {
            try? gate.remove(gate.launchAgent)
            return true
        }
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

    public static var isOn: Bool {
        if #available(macOS 13.0, *) { return SMAppService.mainApp.status == .enabled }
        return FileManager.default.fileExists(atPath: FileGate.shared.launchAgent.path)
    }
}
