// Quick Controls without the Mac: what the tiles say for a given state,
// what a volume key does to the level, how the list of Wi-Fi networks is
// ordered, and the words of the short popups (volume, microphone, Caps
// Lock, Bluetooth, Wi-Fi, power). The adapters that read and change the
// real things are in ConduKit.

import Foundation

/// A sound device.
public struct AudioDevice: Equatable {
    public var id: UInt32
    public var name: String
    public var isDefault: Bool

    public init(id: UInt32, name: String, isDefault: Bool) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
    }
}

/// A Wi-Fi network in range.
public struct WifiNetwork: Equatable {
    /// Empty when macOS doesn't tell (it counts names as the user's location).
    public var name: String
    /// Signal strength as macOS gives it (dBm, about -90 to -30).
    public var signal: Int
    public var secured: Bool
    public var connected: Bool

    public init(name: String, signal: Int, secured: Bool, connected: Bool = false) {
        self.name = name
        self.signal = signal
        self.secured = secured
        self.connected = connected
    }
}

public struct BluetoothDevice: Equatable {
    /// Its address: what it is known by.
    public var id: String
    public var name: String
    public var connected: Bool
    /// 0 to 100, when the device says.
    public var battery: Int?

    public init(id: String, name: String, connected: Bool, battery: Int? = nil) {
        self.id = id
        self.name = name
        self.connected = connected
        self.battery = battery
    }
}

public struct Battery: Equatable {
    /// 0 to 100.
    public var percent: Int
    public var charging: Bool
    /// The charger is in.
    public var pluggedIn: Bool

    public init(percent: Int, charging: Bool, pluggedIn: Bool) {
        self.percent = percent
        self.charging = charging
        self.pluggedIn = pluggedIn
    }
}

/// Everything Quick Controls shows, as last read. Nil: not known, or not there on this Mac.
public struct ControlsState: Equatable {
    public var volume: Double?
    public var muted = false
    public var outputs: [AudioDevice] = []
    public var micMuted: Bool?
    public var wifiOn: Bool?
    public var wifiName: String?
    /// A network is joined, whether or not macOS tells its name.
    public var wifiJoined = false
    public var bluetoothOn: Bool?
    public var bluetoothConnected: [String] = []
    public var dark = false
    public var battery: Battery?

    public init() {}
}

public enum ControlTileID: String, CaseIterable {
    case wifi, bluetooth, dark, mic, nightShift, focus, display, battery
}

public struct ControlTile: Equatable {
    public enum Kind: Equatable {
        /// A click switches it.
        case toggle
        /// A click shows a list in the tab.
        case list
        /// macOS has no public way to switch it: a click opens its page of System Settings.
        case settings
    }

    public var id: ControlTileID
    public var symbols: [String]
    /// In English: `tr` where shown.
    public var label: String
    public var on: Bool
    public var kind: Kind
    /// A second, smaller line (the battery's percent, "Connected"), in English too unless `plain`: a network's or device's own name.
    public var detail = ""
    public var plain = false
}

public enum ControlsLogic {
    /// One press of a volume key: a sixteenth, as on a Mac; with ⇧⌥ a quarter of that.
    public static let step = 1.0 / 16
    public static let fineStep = 1.0 / 64
    /// How often the lists are looked at again while they are open (seconds).
    public static let listEvery = 8.0
    /// A device that was told to connect or disconnect: looked at this often (seconds), and this many times at most.
    public static let linkEvery = 0.2
    public static let linkLooks = 50

    public static func tiles(_ s: ControlsState) -> [ControlTile] {
        let wifiName = s.wifiOn == true ? s.wifiName : nil
        let bt = s.bluetoothConnected
        func word(_ on: Bool?) -> String { on.map { $0 ? "On" : "Off" } ?? "" }
        var out: [ControlTile] = [
            ControlTile(id: .wifi, symbols: [s.wifiOn == false ? "wifi.slash" : "wifi"], label: "Wi-Fi", on: s.wifiOn == true, kind: .list,
                        detail: wifiName ?? (s.wifiOn == true && s.wifiJoined ? "Connected" : word(s.wifiOn)), plain: wifiName != nil),
            ControlTile(id: .bluetooth, symbols: ["dot.radiowaves.left.and.right", "antenna.radiowaves.left.and.right"],
                        label: "Bluetooth", on: s.bluetoothOn == true, kind: .list,
                        detail: s.bluetoothOn == true && !bt.isEmpty ? (bt.count == 1 ? bt[0] : "\(bt.count)") : word(s.bluetoothOn),
                        plain: s.bluetoothOn == true && bt.count == 1),
            ControlTile(id: .dark, symbols: [s.dark ? "moon.fill" : "moon"], label: "Dark mode", on: s.dark, kind: .toggle, detail: word(s.dark)),
        ]
        if let muted = s.micMuted {
            out.append(ControlTile(id: .mic, symbols: [muted ? "mic.slash.fill" : "mic.fill"], label: "Microphone", on: !muted, kind: .toggle,
                                   detail: muted ? "Muted" : "On"))
        } else {
            out.append(ControlTile(id: .mic, symbols: ["mic.slash"], label: "Microphone", on: false, kind: .settings, detail: "None"))
        }
        out += [
            ControlTile(id: .nightShift, symbols: ["sun.max", "sun.max.fill"], label: "Night Shift", on: false, kind: .settings),
            // (Not "Focus": macOS' own name for its page is a word too long for a tile in some languages.)
            ControlTile(id: .focus, symbols: ["moon.circle", "moon.zzz"], label: "Focus mode", on: false, kind: .settings),
            ControlTile(id: .display, symbols: ["display"], label: "Display", on: false, kind: .settings),
        ]
        if let b = s.battery {
            let symbol = b.charging ? "battery.100.bolt" : (b.percent <= 10 ? "battery.0" : (b.percent <= 35 ? "battery.25" : (b.percent <= 60 ? "battery.50" : (b.percent <= 85 ? "battery.75" : "battery.100"))))
            out.append(ControlTile(id: .battery, symbols: [symbol, "battery.100"], label: "Battery", on: b.charging, kind: .settings,
                                   detail: b.charging ? "\(b.percent)% · charging" : "\(b.percent)%"))
        } else {
            out.append(ControlTile(id: .battery, symbols: ["powerplug", "bolt"], label: "Power", on: false, kind: .settings, detail: "No battery"))
        }
        return out
    }

    /// The level after a volume key: up or down a step, kept between 0 and 1,
    /// and landing on whole steps so sixteen presses go from silent to full.
    public static func stepped(_ level: Double, up: Bool, fine: Bool = false) -> Double {
        let s = fine ? fineStep : step
        let steps = (level / s).rounded()
        return clamp((steps + (up ? 1 : -1)) * s, 0, 1)
    }

    public static func percent(_ level: Double) -> String {
        "\(Int((clamp(level, 0, 1) * 100).rounded()))%"
    }

    /// The speaker's sign for a level.
    public static func speaker(_ level: Double, muted: Bool) -> [String] {
        if muted || level <= 0 { return ["speaker.slash.fill"] }
        if level < 0.34 { return ["speaker.wave.1.fill", "speaker.fill"] }
        if level < 0.67 { return ["speaker.wave.2.fill", "speaker.fill"] }
        return ["speaker.wave.3.fill", "speaker.fill"]
    }

    /// The networks as listed: the connected one first, then the strongest;
    /// each name once (its strongest), and those without a name left out.
    public static func networks(_ found: [WifiNetwork], connectedTo: String?) -> [WifiNetwork] {
        var best: [String: WifiNetwork] = [:]
        for var n in found where !n.name.isEmpty {
            n.connected = n.name == connectedTo
            if let have = best[n.name], have.signal >= n.signal { continue }
            best[n.name] = n
        }
        return best.values.sorted { a, b in
            if a.connected != b.connected { return a.connected }
            if a.signal != b.signal { return a.signal > b.signal }
            return a.name < b.name
        }
    }

    /// One to three bars for a signal.
    public static func bars(_ signal: Int) -> Int {
        signal >= -60 ? 3 : (signal >= -75 ? 2 : 1)
    }

    /// The devices as listed: connected ones first, then by name.
    public static func devices(_ found: [BluetoothDevice]) -> [BluetoothDevice] {
        found.filter { !$0.name.isEmpty }.sorted { a, b in
            if a.connected != b.connected { return a.connected }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    // MARK: The popups
    //
    // A one-word popup has room for one word beside the notch: its sign says
    // what it is about, its title the state, and its body names the thing.

    public static func volumePopup(_ level: Double, muted: Bool) -> Popup {
        Popup(kind: .level(muted ? 0 : clamp(level, 0, 1)), symbols: speaker(level, muted: muted), title: tr("Volume"),
              body: muted ? tr("Muted") : percent(level), key: "volume")
    }

    public static func micPopup(muted: Bool) -> Popup {
        Popup(kind: .word, symbols: [muted ? "mic.slash.fill" : "mic.fill"], title: muted ? tr("Muted") : tr("On"), body: tr("Microphone"), key: "mic")
    }

    public static func capsPopup(on: Bool) -> Popup {
        Popup(kind: .word, symbols: [on ? "capslock.fill" : "capslock"], title: on ? tr("On") : tr("Off"), body: tr("Caps Lock"), key: "caps")
    }

    /// Without a name (macOS doesn't tell it without the Bluetooth permission) it says only that something came or went.
    public static func bluetoothPopup(_ name: String?, connected: Bool, battery: Int?) -> Popup {
        let word = connected ? (battery.map { "\(tr("Connected")) · \($0)%" } ?? tr("Connected")) : tr("Disconnected")
        return Popup(kind: .message, symbols: ["dot.radiowaves.left.and.right", "antenna.radiowaves.left.and.right"], title: name?.isEmpty == false ? name! : tr("Bluetooth"),
                     body: word, action: Action("tab", PanelID.controls.rawValue), key: "bluetooth.\(name ?? "")")
    }

    public static func wifiPopup(_ name: String?, connected: Bool) -> Popup {
        Popup(kind: .message, symbols: [connected ? "wifi" : "wifi.slash"], title: name?.isEmpty == false ? name! : tr("Wi-Fi"),
              body: connected ? tr("Connected") : tr("Disconnected"), action: Action("tab", PanelID.controls.rawValue), key: "wifi")
    }

    public static func powerPopup(_ b: Battery) -> Popup {
        Popup(kind: .word, symbols: [b.pluggedIn ? "battery.100.bolt" : "battery.75", "bolt.fill"], title: "\(b.percent)%",
              body: b.pluggedIn ? tr("Charger connected") : tr("On battery"), key: "power")
    }

    /// What is worth a popup between two readings of the battery: the charger going in or out, nothing else.
    public static func powerChanged(_ before: Battery?, _ now: Battery?) -> Bool {
        guard let b = before, let n = now else { return false }
        return b.pluggedIn != n.pluggedIn
    }

    /// What is worth a popup between two looks at Wi-Fi: true for a network joined, false for one left. A name
    /// macOS begins or stops telling (the Location permission) is no other network.
    public static func wifiChange(_ before: (joined: Bool, name: String?), _ now: (joined: Bool, name: String?)) -> Bool? {
        guard now.joined else { return before.joined ? false : nil }
        guard before.joined else { return true }
        if let was = before.name, let name = now.name, was != name { return true }
        return nil
    }

    /// The Bluetooth devices that came or went between two looks: (device, connected now).
    public static func bluetoothChanges(_ before: [BluetoothDevice], _ now: [BluetoothDevice]) -> [(device: BluetoothDevice, connected: Bool)] {
        let was = Set(before.filter { $0.connected }.map { $0.id })
        let isNow = Set(now.filter { $0.connected }.map { $0.id })
        let came = now.filter { $0.connected && !was.contains($0.id) }.map { ($0, true) }
        let went = before.filter { $0.connected && !isNow.contains($0.id) }.map { ($0, false) }
        return came + went
    }
}
