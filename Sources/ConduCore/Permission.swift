// Where one of macOS' permissions stands, found out without macOS asking the
// user anything. Condu doesn't remember a permission itself: macOS may take
// one back (the user did, or Condu was rebuilt or updated), and what Condu
// remembered would then bring up the question out of nowhere.
//
// And which setting needs which of them (`Need`), in the words the Settings
// window shows below that setting: a switch that is on and does nothing must
// say why.

public enum Permission: String {
    case allowed
    /// Nobody has answered yet: using the thing now would bring up macOS' question.
    case unasked
    case refused
    /// It can't be told just now (the other app isn't running).
    case unknown
}

public enum Need: String, CaseIterable {
    case accessibility
    case fullDisk = "full-disk"
    case screenRecording = "screen-recording"
    case location, bluetooth
    /// Automation, for each app Condu speaks to: macOS asks for each of them.
    case music, spotify
    case systemEvents = "system-events"

    /// As macOS calls it, in English; shown through `tr`.
    public var title: String {
        switch self {
        case .accessibility:
            // Under its old name macOS 27.3 lists only apps for people who need them, such as screen readers.
            if #available(macOS 27.3, *) { return "System & App Protection Override" }
            return "Accessibility"
        case .fullDisk: return "Full Disk Access"
        case .screenRecording: return "Screen Recording"
        case .location: return "Location"
        case .bluetooth: return "Bluetooth"
        case .music: return "Automation: Music"
        case .spotify: return "Automation: Spotify"
        case .systemEvents: return "Automation: System Events"
        }
    }

    /// What Condu wants it for.
    public var purpose: String {
        switch self {
        case .accessibility: 
            return "For the volume keys, Caps Lock, and to leave the menu bar free. macOS lists everything this permission could allow, but you can give it with an easy mind: Condu uses it for nothing else, keeps nothing it sees with it and sends none of it anywhere. You can take it back at any time."
        case .fullDisk: return "For the notifications of other apps. Condu only reads them."
        case .screenRecording: return "For screenshots that show other apps."
        case .location: return "For the names of Wi-Fi networks. Condu never asks where you are."
        case .bluetooth: return "For your devices by name, and to connect them."
        case .music, .spotify: return "For the cover, the place in the song and the buttons."
        case .systemEvents: return "For switching dark mode."
        }
    }

    /// Works without it, only not in full: what the permission adds. Nil when the setting does nothing without it.
    public var adds: String? {
        switch self {
        case .location: return "With the Location permission the network's name is shown too."
        case .bluetooth: return "With the Bluetooth permission the device's name is shown too."
        default: return nil
        }
    }
}

/// One line about a permission: what it says, how it is marked, and the button beside it.
public struct NeedLine: Equatable {
    public enum Mark { case good, missing, plain }
    public var mark: Mark
    /// In the user's language already.
    public var text: String
    public var button: String?

    private static func button(_ p: Permission) -> String? {
        switch p {
        case .allowed: return nil
        // macOS asks once: only while nobody has answered can a button bring up its question.
        case .unasked: return tr("Allow…")
        case .refused, .unknown: return tr("Open System Settings…")
        }
    }

    /// Below a setting that needs it. While the setting is off nothing is missing, so there is nothing to press.
    public static func below(_ need: Need, _ p: Permission, on: Bool) -> NeedLine {
        if p == .allowed { return NeedLine(mark: .good, text: trf("{} is allowed", tr(need.title)), button: nil) }
        let text = need.adds.map { tr($0) } ?? trf("Needs a permission from macOS: {}", tr(need.title))
        return NeedLine(mark: on && need.adds == nil ? .missing : .plain, text: text, button: on && !(need == .location && p == .unknown) ? button(p) : nil)
    }

    /// On the page that lists them all.
    public static func listed(_ need: Need, _ p: Permission) -> NeedLine {
        switch p {
        case .allowed: return NeedLine(mark: .good, text: tr("Allowed"), button: nil)
        case .unasked: return NeedLine(mark: .plain, text: tr("Not asked yet"), button: button(p))
        case .refused: return NeedLine(mark: .missing, text: tr("Not allowed"), button: button(p))
        case .unknown:
            // (macOS tells where Location stands a moment after the start.)
            if need == .location { return NeedLine(mark: .plain, text: tr("Looking…"), button: nil) }
            return NeedLine(mark: .plain, text: need == .fullDisk ? tr("Not used: the Mac's notifications are switched off")
                : tr("Can't be told while that app isn't running"), button: button(p))
        }
    }
}
