// The Mac's own switches, for Quick Controls and the short popups: sound
// (Core Audio), Wi-Fi (CoreWLAN), Bluetooth devices (IOBluetooth), the
// battery (I/O Kit's power sources), light and dark (System Events), and
// the volume keys (an event tap). Each stands behind a protocol; all of them
// change only what a user may change in System Settings without an
// administrator, and only when the user presses something.
//
// What needs a permission is never asked for from here on its own: the
// names of Wi-Fi networks (Location), Bluetooth, System Events
// (Automation), the volume keys (Accessibility). Without it the thing
// simply isn't there, and the tab says how to allow it.

import AppKit
import ConduCore
import CoreAudio
import CoreLocation
import CoreWLAN
import CoreBluetooth
import IOBluetooth
import IOKit.ps

/// Several listeners for one thing: the Mac is listened to while there is at least one.
public final class Watchers<Event> {
    private var all: [Int: (Event) -> Void] = [:]
    private var next = 1

    public init() {}

    public var isEmpty: Bool { all.isEmpty }

    public func add(_ w: @escaping (Event) -> Void) -> Int {
        next += 1
        all[next] = w
        return next
    }

    public func remove(_ token: Int) { all[token] = nil }

    public func tell(_ event: Event) {
        for w in all.values { w(event) }
    }
}

// MARK: Sound

public enum AudioChange {
    case volume, device, mic
}

public protocol AudioSource: AnyObject {
    /// The level of the output in use, 0 to 1; nil when it has none to set (some screens' speakers).
    var volume: Double? { get }
    var muted: Bool { get }
    func setVolume(_ level: Double)
    func setMuted(_ muted: Bool)
    func outputs() -> [AudioDevice]
    func setOutput(_ id: UInt32)
    /// Nil when there is no microphone.
    var micMuted: Bool? { get }
    func setMicMuted(_ muted: Bool)
    /// Calls `changed` on the main thread; gives back what `unwatch` takes.
    func watch(_ changed: @escaping (AudioChange) -> Void) -> Int
    func unwatch(_ token: Int)
}

public final class MacAudio: AudioSource {
    private let watchers = Watchers<AudioChange>()
    private var listening: [AudioEar] = []
    private var changes: [AudioChange] = []
    private var otherDevice = false, telling = false
    /// How often Core Audio called, for the tests.
    private(set) var heard = 0
    private static let system = AudioObjectID(kAudioObjectSystemObject)
    /// The one level a device shows to the user, whatever channels it has ('vmvc').
    private static let mainVolume: AudioObjectPropertySelector = 0x766D_7663
    private static let output = kAudioObjectPropertyScopeOutput
    private static let input = kAudioObjectPropertyScopeInput

    public init() {}

    private func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: 0)
    }

    private func read<T>(_ object: AudioObjectID, _ addr: AudioObjectPropertyAddress, _ start: T) -> T? {
        var a = addr, value = start
        var size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectHasProperty(object, &a), AudioObjectGetPropertyData(object, &a, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private func write<T>(_ object: AudioObjectID, _ addr: AudioObjectPropertyAddress, _ value: T) {
        var a = addr, v = value
        var settable: DarwinBoolean = false
        guard AudioObjectHasProperty(object, &a), AudioObjectIsPropertySettable(object, &a, &settable) == noErr, settable.boolValue else { return }
        AudioObjectSetPropertyData(object, &a, 0, nil, UInt32(MemoryLayout<T>.size), &v)
    }

    private var outputDevice: AudioObjectID? {
        read(MacAudio.system, address(kAudioHardwarePropertyDefaultOutputDevice), AudioObjectID(0)).flatMap { $0 == 0 ? nil : $0 }
    }

    private var inputDevice: AudioObjectID? {
        read(MacAudio.system, address(kAudioHardwarePropertyDefaultInputDevice), AudioObjectID(0)).flatMap { $0 == 0 ? nil : $0 }
    }

    public var volume: Double? {
        guard let d = outputDevice, let v = read(d, address(MacAudio.mainVolume, MacAudio.output), Float32(0)) else { return nil }
        return Double(clamp(v, 0, 1))
    }

    public var muted: Bool {
        guard let d = outputDevice else { return false }
        return (read(d, address(kAudioDevicePropertyMute, MacAudio.output), UInt32(0)) ?? 0) != 0
    }

    public func setVolume(_ level: Double) {
        guard let d = outputDevice else { return }
        write(d, address(MacAudio.mainVolume, MacAudio.output), Float32(clamp(level, 0, 1)))
    }

    public func setMuted(_ muted: Bool) {
        guard let d = outputDevice else { return }
        write(d, address(kAudioDevicePropertyMute, MacAudio.output), UInt32(muted ? 1 : 0))
    }

    public func outputs() -> [AudioDevice] {
        var a = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(MacAudio.system, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(MacAudio.system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        let current = outputDevice
        return ids.compactMap { id in
            // One that plays sound: it has streams going out.
            var streams = address(kAudioDevicePropertyStreams, MacAudio.output)
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &streamSize) == noErr, streamSize > 0 else { return nil }
            var nameAddr = address(kAudioObjectPropertyName)
            var name: Unmanaged<CFString>?
            var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            guard AudioObjectGetPropertyData(id, &nameAddr, 0, nil, &nameSize, &name) == noErr, let text = name?.takeRetainedValue() as String?,
                  !text.isEmpty else { return nil }
            return AudioDevice(id: id, name: text, isDefault: id == current)
        }
    }

    public func setOutput(_ id: UInt32) {
        guard outputs().contains(where: { $0.id == id }) else { return }
        write(MacAudio.system, address(kAudioHardwarePropertyDefaultOutputDevice), AudioObjectID(id))
    }

    public var micMuted: Bool? {
        guard let d = inputDevice else { return nil }
        return read(d, address(kAudioDevicePropertyMute, MacAudio.input), UInt32(0)).map { $0 != 0 }
    }

    public func setMicMuted(_ muted: Bool) {
        guard let d = inputDevice else { return }
        write(d, address(kAudioDevicePropertyMute, MacAudio.input), UInt32(muted ? 1 : 0))
    }

    public func watch(_ changed: @escaping (AudioChange) -> Void) -> Int {
        let token = watchers.add(changed)
        if listening.isEmpty { listen() }
        return token
    }

    public func unwatch(_ token: Int) {
        watchers.remove(token)
        if watchers.isEmpty { deafen() }
    }

    private func listen() {
        func on(_ object: AudioObjectID, _ addr: AudioObjectPropertyAddress, _ change: AudioChange, again: Bool = false) {
            if let ear = AudioEar(object, addr, { [weak self] in self?.hear(change, again: again) }) { listening.append(ear) }
        }
        on(MacAudio.system, address(kAudioHardwarePropertyDefaultOutputDevice), .device, again: true)
        on(MacAudio.system, address(kAudioHardwarePropertyDefaultInputDevice), .mic, again: true)
        on(MacAudio.system, address(kAudioHardwarePropertyDevices), .device)
        if let d = outputDevice {
            on(d, address(MacAudio.mainVolume, MacAudio.output), .volume)
            on(d, address(kAudioDevicePropertyMute, MacAudio.output), .volume)
        }
        if let d = inputDevice { on(d, address(kAudioDevicePropertyMute, MacAudio.input), .mic) }
    }

    private func deafen() {
        listening.forEach { $0.stop() }
        listening = []
    }

    /// Another device is in use: its own level and mute are what count now. (Internal, for the tests.)
    func listenAgain() {
        deafen()
        if !watchers.isEmpty { listen() }
    }

    /// Core Audio says one thing several times over (for every part of a
    /// device): what came in together is told once, a moment later.
    private func hear(_ change: AudioChange, again: Bool) {
        heard += 1
        if again { otherDevice = true }
        if !changes.contains(change) { changes.append(change) }
        guard changes.count == 1, !telling else { return }
        telling = true
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let all = self.changes, again = self.otherDevice
            self.changes = []
            self.otherDevice = false
            self.telling = false
            if again { self.listenAgain() }
            all.forEach { self.watchers.tell($0) }
        }
    }

    deinit { deafen() }
}

/// One thing of Core Audio that is listened to, until `stop`.
///
/// With a plain function and a number, not with the block form: Swift hands
/// Core Audio a new copy of a block at every call, so a block is never found
/// again when it is to be taken away, and Core Audio says it worked all the
/// same. The listeners then doubled at every change of device, until one
/// press of the microphone tile kept Condu busy for nine seconds.
final class AudioEar {
    private static let lock = NSLock()
    private static var all: [Int: () -> Void] = [:]
    private static var next = 0

    private let object: AudioObjectID
    private var address: AudioObjectPropertyAddress
    private let id: Int

    private static let proc: AudioObjectPropertyListenerProc = { _, _, _, who in
        let id = Int(bitPattern: who)
        // On one of Core Audio's own threads here. One that was stopped meanwhile is no longer in the list.
        DispatchQueue.main.async { AudioEar.find(id)?() }
        return noErr
    }

    private static func find(_ id: Int) -> (() -> Void)? {
        lock.lock()
        defer { lock.unlock() }
        return all[id]
    }

    /// Calls `heard` on the main thread; nil when the object has no such thing.
    init?(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ heard: @escaping () -> Void) {
        self.object = object
        self.address = address
        AudioEar.lock.lock()
        AudioEar.next += 1
        id = AudioEar.next
        AudioEar.all[id] = heard
        AudioEar.lock.unlock()
        guard AudioObjectHasProperty(object, &self.address),
              AudioObjectAddPropertyListener(object, &self.address, AudioEar.proc, UnsafeMutableRawPointer(bitPattern: id)) == noErr else {
            forget()
            return nil
        }
    }

    private func forget() {
        AudioEar.lock.lock()
        AudioEar.all[id] = nil
        AudioEar.lock.unlock()
    }

    func stop() {
        forget()
        AudioObjectRemovePropertyListener(object, &address, AudioEar.proc, UnsafeMutableRawPointer(bitPattern: id))
    }
}

// MARK: Wi-Fi

public protocol WifiSource: AnyObject {
    /// Nil when the Mac has no Wi-Fi.
    var on: Bool? { get }
    /// The network joined; nil when none, or when macOS doesn't tell (it counts names as the user's location).
    var name: String? { get }
    /// Whether a network is joined. macOS tells this without the Location permission.
    var joined: Bool { get }
    /// False when macOS didn't let Condu switch it.
    func setPower(_ on: Bool) -> Bool
    /// The networks in range. Slow: done in the background.
    func networks() -> [WifiNetwork]
    /// Whether macOS tells the networks' names (the Location permission). Never makes it ask.
    var namesPermission: Permission { get }
    /// Makes macOS ask the user for it (its Location question). Once that was answered, macOS doesn't ask again.
    func askForNames()
    func watch(_ changed: @escaping (()) -> Void) -> Int
    func unwatch(_ token: Int)
}

public extension WifiSource {
    var namesAllowed: Bool { namesPermission == .allowed }
}

public final class MacWifi: NSObject, WifiSource, CWEventDelegate, CLLocationManagerDelegate {
    private let watchers = Watchers<Void>()
    /// One for as long as Condu runs. A new one says "not asked yet" until macOS has answered it a moment
    /// later: with a new one at every look, a permission given before the last start was never seen.
    private lazy var location: CLLocationManager = {
        let manager = CLLocationManager()
        manager.delegate = self
        madeAt = Date()
        return manager
    }()
    private var madeAt = Date()
    /// macOS has said where the permission stands (it does so once by itself, right after the start).
    private var told = false

    private var interface: CWInterface? { CWWiFiClient.shared().interface() }

    public var on: Bool? { interface?.powerOn() }
    public var name: String? { interface.flatMap { $0.powerOn() ? $0.ssid() : nil } }
    /// The strength of the signal is 0 while no network is joined (so Apple's description says).
    public var joined: Bool { interface.map { $0.powerOn() && ($0.rssiValue() != 0 || $0.ssid() != nil) } ?? false }

    public func setPower(_ on: Bool) -> Bool {
        guard let i = interface else { return false }
        return (try? i.setPower(on)) != nil
    }

    public func networks() -> [WifiNetwork] {
        guard let i = interface, i.powerOn() else { return [] }
        let found = (try? i.scanForNetworks(withName: nil)) ?? i.cachedScanResults() ?? []
        return found.map { WifiNetwork(name: $0.ssid ?? "", signal: $0.rssiValue, secured: !$0.supportsSecurity(.none)) }
    }

    public var namesPermission: Permission {
        // Location Services switched off for the whole Mac: System Settings is the place for that too.
        guard CLLocationManager.locationServicesEnabled() else { return .refused }
        let status: CLAuthorizationStatus
        if #available(macOS 11.0, *) { status = location.authorizationStatus } else { status = CLLocationManager.authorizationStatus() }
        switch status {
        case .authorizedAlways, .authorized: return .allowed
        // (Should macOS never say it, two seconds are enough to believe it.)
        case .notDetermined: return told || Date().timeIntervalSince(madeAt) > 2 ? .unasked : .unknown
        default: return .refused
        }
    }

    public func askForNames() { location.requestWhenInUseAuthorization() }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        told = true
        watchers.tell(())
    }

    public func watch(_ changed: @escaping (()) -> Void) -> Int {
        let token = watchers.add(changed)
        _ = location
        let client = CWWiFiClient.shared()
        client.delegate = self
        try? client.startMonitoringEvent(with: .powerDidChange)
        try? client.startMonitoringEvent(with: .ssidDidChange)
        try? client.startMonitoringEvent(with: .linkDidChange)
        return token
    }

    public func unwatch(_ token: Int) {
        watchers.remove(token)
        if watchers.isEmpty {
            try? CWWiFiClient.shared().stopMonitoringAllEvents()
            CWWiFiClient.shared().delegate = nil
        }
    }

    public func powerStateDidChangeForWiFiInterface(withName interfaceName: String) {
        DispatchQueue.main.async { [weak self] in self?.watchers.tell(()) }
    }

    public func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        DispatchQueue.main.async { [weak self] in self?.watchers.tell(()) }
    }

    public func linkDidChangeForWiFiInterface(withName interfaceName: String) {
        DispatchQueue.main.async { [weak self] in self?.watchers.tell(()) }
    }
}

// MARK: Bluetooth

public protocol BluetoothSource: AnyObject {
    /// Whether macOS lets Condu use Bluetooth. Never makes it ask; everything else here may.
    var permission: Permission { get }
    /// Nil when the Mac has no Bluetooth, or macOS doesn't let Condu ask.
    var on: Bool? { get }
    /// The devices paired with this Mac.
    func devices() -> [BluetoothDevice]
    /// Slow: done in the background. False when it didn't work.
    func connect(_ id: String) -> Bool
    func disconnect(_ id: String) -> Bool
    func watch(_ changed: @escaping (()) -> Void) -> Int
    func unwatch(_ token: Int)
}

public final class MacBluetooth: NSObject, BluetoothSource {
    private let watchers = Watchers<Void>()
    private var arrivals: IOBluetoothUserNotification?
    private var departures: [String: IOBluetoothUserNotification] = [:]

    public var permission: Permission {
        switch CBManager.authorization {
        case .allowedAlways: return .allowed
        case .denied, .restricted: return .refused
        case .notDetermined: return .unasked
        @unknown default: return .unknown
        }
    }

    public var on: Bool? {
        guard let controller = IOBluetoothHostController.default() else { return nil }
        return controller.powerState == kBluetoothHCIPowerStateON
    }

    private func paired() -> [IOBluetoothDevice] {
        IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
    }

    public func devices() -> [BluetoothDevice] {
        paired().map { BluetoothDevice(id: $0.addressString ?? "", name: $0.name ?? "", connected: $0.isConnected()) }.filter { !$0.id.isEmpty }
    }

    public func connect(_ id: String) -> Bool {
        guard let d = paired().first(where: { $0.addressString == id }) else { return false }
        return d.isConnected() || d.openConnection() == kIOReturnSuccess
    }

    public func disconnect(_ id: String) -> Bool {
        guard let d = paired().first(where: { $0.addressString == id }) else { return false }
        return !d.isConnected() || d.closeConnection() == kIOReturnSuccess
    }

    public func watch(_ changed: @escaping (()) -> Void) -> Int {
        let token = watchers.add(changed)
        if arrivals == nil {
            arrivals = IOBluetoothDevice.register(forConnectNotifications: self, selector: #selector(came(_:device:)))
            for d in paired() where d.isConnected() { follow(d) }
        }
        return token
    }

    public func unwatch(_ token: Int) {
        watchers.remove(token)
        guard watchers.isEmpty else { return }
        arrivals?.unregister()
        arrivals = nil
        departures.values.forEach { $0.unregister() }
        departures = [:]
    }

    private func follow(_ device: IOBluetoothDevice) {
        guard let id = device.addressString, departures[id] == nil else { return }
        departures[id] = device.register(forDisconnectNotification: self, selector: #selector(went(_:device:)))
    }

    @objc private func came(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        follow(device)
        watchers.tell(())
    }

    @objc private func went(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        if let id = device.addressString {
            departures[id]?.unregister()
            departures[id] = nil
        }
        watchers.tell(())
    }
}

// MARK: The battery

public protocol PowerSource: AnyObject {
    /// Nil on a Mac without a battery.
    func battery() -> Battery?
    func watch(_ changed: @escaping (()) -> Void) -> Int
    func unwatch(_ token: Int)
}

public final class MacPower: PowerSource {
    private let watchers = Watchers<Void>()
    private var source: CFRunLoopSource?

    public init() {}

    public func battery() -> Battery? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for item in list {
            guard let d = IOPSGetPowerSourceDescription(blob, item)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType, let now = d[kIOPSCurrentCapacityKey] as? Int,
                  let most = d[kIOPSMaxCapacityKey] as? Int, most > 0 else { continue }
            return Battery(percent: clamp(Int((Double(now) * 100 / Double(most)).rounded()), 0, 100), charging: d[kIOPSIsChargingKey] as? Bool ?? false,
                           pluggedIn: d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }

    public func watch(_ changed: @escaping (()) -> Void) -> Int {
        let token = watchers.add(changed)
        if source == nil {
            let me = Unmanaged.passUnretained(self).toOpaque()
            source = IOPSNotificationCreateRunLoopSource({ context in
                guard let context = context else { return }
                Unmanaged<MacPower>.fromOpaque(context).takeUnretainedValue().watchers.tell(())
            }, me)?.takeRetainedValue()
            if let s = source { CFRunLoopAddSource(CFRunLoopGetMain(), s, .defaultMode) }
        }
        return token
    }

    public func unwatch(_ token: Int) {
        watchers.remove(token)
        if watchers.isEmpty, let s = source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .defaultMode)
            source = nil
        }
    }
}

// MARK: Light and dark

public protocol AppearanceSource: AnyObject {
    var dark: Bool { get }
    /// Switches the Mac between light and dark. The first time, macOS asks
    /// the user (Automation, System Events). False when it didn't work.
    func setDark(_ dark: Bool) -> Bool
    /// Whether Condu may tell System Events to. Never makes macOS ask; `unknown` while System Events isn't running.
    var permission: Permission { get }
    /// Lets macOS ask, if nobody has answered yet, and waits for the answer: never on the main thread.
    func request() -> Permission
}

public final class MacAppearance: AppearanceSource {
    private static let systemEvents = "com.apple.systemevents"

    public init() {}

    public var permission: Permission { Automation.look(MacAppearance.systemEvents, asking: false) }
    public func request() -> Permission { Automation.look(MacAppearance.systemEvents, asking: true) }

    public var dark: Bool {
        // What macOS itself keeps for every app to read: there while dark, gone while light.
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle")?.lowercased() == "dark"
    }

    public func setDark(_ dark: Bool) -> Bool {
        let source = """
        with timeout of 3 seconds
        tell application "System Events" to tell appearance preferences to set dark mode to \(dark ? "true" : "false")
        end timeout
        """
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        return error == nil
    }
}

// MARK: The volume keys and Caps Lock

public enum KeyEvent: Equatable {
    case volumeUp(fine: Bool)
    case volumeDown(fine: Bool)
    case mute
    case capsLock(Bool)
}

public protocol KeySource: AnyObject {
    /// Whether macOS lets Condu see these keys (Accessibility). Never asks.
    var trusted: Bool { get }
    /// Starts listening; `on` says whether the key was taken (then macOS
    /// doesn't act on it, and doesn't show its own popup). False when not trusted.
    func start(_ on: @escaping (KeyEvent) -> Bool) -> Bool
    func stop()
}

public final class MacKeys: KeySource {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    fileprivate var handler: ((KeyEvent) -> Bool)?
    /// macOS' numbers for the keys on the top row.
    private static let soundUp = 0, soundDown = 1, mute = 7
    /// macOS' number for the kind of event those keys send.
    private static let systemDefined: UInt32 = 14

    public init() {}

    public var trusted: Bool { AXIsProcessTrusted() }

    public func start(_ on: @escaping (KeyEvent) -> Bool) -> Bool {
        stop()
        guard trusted else { return false }
        handler = on
        let mask = CGEventMask(1 << MacKeys.systemDefined) | CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
                                           callback: { _, type, event, context in
                                               guard let context = context else { return Unmanaged.passUnretained(event) }
                                               let keys = Unmanaged<MacKeys>.fromOpaque(context).takeUnretainedValue()
                                               return keys.seen(type, event) ? nil : Unmanaged.passUnretained(event)
                                           }, userInfo: me) else {
            handler = nil
            return false
        }
        tap = port
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        if let s = source { CFRunLoopAddSource(CFRunLoopGetMain(), s, .commonModes) }
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    public func stop() {
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false) }
        source = nil
        tap = nil
        handler = nil
    }

    /// True when the key was taken and macOS should not see it.
    private func seen(_ type: CGEventType, _ event: CGEvent) -> Bool {
        // macOS switches a tap off when it was slow once: on again.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return false
        }
        guard let handler = handler else { return false }
        if type == .flagsChanged {
            if event.getIntegerValueField(.keyboardEventKeycode) == 57 { _ = handler(.capsLock(event.flags.contains(.maskAlphaShift))) }
            return false
        }
        guard type.rawValue == MacKeys.systemDefined, let ns = NSEvent(cgEvent: event), ns.subtype.rawValue == 8 else { return false }
        let key = (ns.data1 & 0xFFFF_0000) >> 16
        let down = ((ns.data1 & 0xFF00) >> 8) == 0xA
        let fine = ns.modifierFlags.contains(.shift) && ns.modifierFlags.contains(.option)
        let what: KeyEvent
        switch key {
        case MacKeys.soundUp: what = .volumeUp(fine: fine)
        case MacKeys.soundDown: what = .volumeDown(fine: fine)
        case MacKeys.mute: what = .mute
        default: return false
        }
        // The key going up belongs to the key going down: taken or left together.
        if down {
            let took = handler(what)
            if took { taken.insert(key) } else { taken.remove(key) }
            return took
        }
        return taken.contains(key)
    }

    /// The keys whose last press was taken.
    private var taken: Set<Int> = []
}

public extension Services {
    var audio: AudioSource { self.get("audio") { MacAudio() as AudioSource } }
    var wifi: WifiSource { self.get("wifi") { MacWifi() as WifiSource } }
    var bluetooth: BluetoothSource { self.get("bluetooth") { MacBluetooth() as BluetoothSource } }
    var power: PowerSource { self.get("power") { MacPower() as PowerSource } }
    var appearance: AppearanceSource { self.get("appearance") { MacAppearance() as AppearanceSource } }
    var keys: KeySource { self.get("keys") { MacKeys() as KeySource } }
}

/// A Mac that is only told, for tests: no real switch is read or touched.
public final class ScriptedControls: AudioSource, WifiSource, AppearanceSource, KeySource {
    public var level: Double? = 0.5
    public var isMuted = false
    public var devices_: [AudioDevice] = [AudioDevice(id: 1, name: "Speakers", isDefault: true)]
    public var mic: Bool? = false
    public var wifiOn: Bool? = true
    public var wifiName: String?
    public var found: [WifiNetwork] = []
    public var names = true
    /// While `names` is false: the user said no, and macOS doesn't ask again.
    public var namesRefused = false
    /// While `names` is false: macOS hasn't said yet, as in the first moment after the start.
    public var namesUnknown = false
    public var refusesPower = false
    public var bluetoothOn: Bool? = true
    /// What macOS says about Bluetooth. While it is `unasked`, anything asked of Bluetooth brings up the question.
    public var bluetoothPermission = Permission.allowed
    /// How often it was brought up.
    public private(set) var bluetoothQuestions = 0
    public var paired: [BluetoothDevice] = []
    public var refusesConnect = false
    /// How many looks later a device that was told to connect or disconnect has done so. macOS says "done" at once.
    public var bluetoothLag = 0
    private var late: (id: String, connected: Bool, looks: Int)?
    public var power: Battery?
    public var isDark = false
    public var refusesDark = false
    /// What macOS says about System Events.
    public var darkPermission = Permission.allowed
    public var isTrusted = false
    /// Everything that was asked of the Mac, in order.
    public private(set) var did: [String] = []

    private let audioWatchers = Watchers<AudioChange>()
    private let wifiWatchers = Watchers<Void>()
    private let bluetoothWatchers = Watchers<Void>()
    private let wirelessWatchers = Watchers<Void>()
    private let powerWatchers = Watchers<Void>()
    private var keyHandler: ((KeyEvent) -> Bool)?

    public init() {}

    // Sound
    public var volume: Double? { level }
    public var muted: Bool { isMuted }
    public func setVolume(_ level: Double) {
        guard self.level != nil else { return }
        self.level = clamp(level, 0, 1)
        did.append("volume \(Int((level * 100).rounded()))")
        audioWatchers.tell(.volume)
    }
    public func setMuted(_ muted: Bool) {
        isMuted = muted
        did.append("mute \(muted)")
        audioWatchers.tell(.volume)
    }
    public func outputs() -> [AudioDevice] { devices_ }
    public func setOutput(_ id: UInt32) {
        guard devices_.contains(where: { $0.id == id }) else { return }
        devices_ = devices_.map { AudioDevice(id: $0.id, name: $0.name, isDefault: $0.id == id) }
        did.append("output \(id)")
        audioWatchers.tell(.device)
    }
    public var micMuted: Bool? { mic }
    public func setMicMuted(_ muted: Bool) {
        guard mic != nil else { return }
        mic = muted
        did.append("mic \(muted)")
        audioWatchers.tell(.mic)
    }
    public func watch(_ changed: @escaping (AudioChange) -> Void) -> Int { audioWatchers.add(changed) }
    /// As if it had changed elsewhere (a key, another app).
    public func say(_ change: AudioChange) { audioWatchers.tell(change) }

    // Wi-Fi
    public var on: Bool? { wifiOn }
    public var name: String? { wifiOn == true && names ? wifiName : nil }
    public var joined: Bool { wifiOn == true && wifiName != nil }
    public func setPower(_ on: Bool) -> Bool {
        did.append("wifi \(on)")
        guard !refusesPower, wifiOn != nil else { return false }
        wifiOn = on
        wifiWatchers.tell(())
        return true
    }
    public func networks() -> [WifiNetwork] {
        did.append("scan")
        return wifiOn == true ? found.map { WifiNetwork(name: names ? $0.name : "", signal: $0.signal, secured: $0.secured) } : []
    }
    public var namesPermission: Permission { names ? .allowed : (namesUnknown ? .unknown : (namesRefused ? .refused : .unasked)) }
    public func askForNames() { did.append("ask for names") }
    public func watch(_ changed: @escaping (()) -> Void) -> Int { wifiWatchers.add(changed) }
    public func sayWifi() { wifiWatchers.tell(()) }

    // Bluetooth, the battery: told apart by what `unwatch` is given back.
    public func devices() -> [BluetoothDevice] {
        did.append("devices")
        guard bluetoothPermission == .allowed else {
            if bluetoothPermission == .unasked { bluetoothQuestions += 1 }
            return []
        }
        if let l = late {
            late = l.looks > 1 ? (l.id, l.connected, l.looks - 1) : nil
            if late == nil, let i = paired.firstIndex(where: { $0.id == l.id }) { paired[i].connected = l.connected }
        }
        return paired
    }
    public func connect(_ id: String) -> Bool { link(id, true) }
    public func disconnect(_ id: String) -> Bool { link(id, false) }
    private func link(_ id: String, _ connected: Bool) -> Bool {
        did.append("\(connected ? "connect" : "disconnect") \(id)")
        guard !refusesConnect, let i = paired.firstIndex(where: { $0.id == id }) else { return false }
        guard bluetoothLag == 0 else {
            late = (id, connected, bluetoothLag)
            return true
        }
        paired[i].connected = connected
        bluetoothWatchers.tell(())
        return true
    }
    public func watchBluetooth(_ changed: @escaping (()) -> Void) -> Int { bluetoothWatchers.add(changed) }
    public func sayBluetooth() { bluetoothWatchers.tell(()) }
    public var bluetoothWatched: Bool { !bluetoothWatchers.isEmpty }
    /// The same devices as they are seen without the permission (`ScriptedWireless`).
    public func watchWireless(_ changed: @escaping (()) -> Void) -> Int { wirelessWatchers.add(changed) }
    public func sayWireless() { wirelessWatchers.tell(()) }

    public func battery() -> Battery? { power }
    public func watchPower(_ changed: @escaping (()) -> Void) -> Int { powerWatchers.add(changed) }
    public func sayPower() { powerWatchers.tell(()) }

    public func unwatch(_ token: Int) {
        audioWatchers.remove(token)
        wifiWatchers.remove(token)
        bluetoothWatchers.remove(token)
        wirelessWatchers.remove(token)
        powerWatchers.remove(token)
    }

    // Light and dark
    public var dark: Bool { isDark }
    public func setDark(_ dark: Bool) -> Bool {
        did.append("dark \(dark)")
        guard !refusesDark else { return false }
        isDark = dark
        return true
    }

    public var permission: Permission { darkPermission }
    public func request() -> Permission {
        did.append("ask for system events")
        return darkPermission
    }

    // Keys
    public var trusted: Bool { isTrusted }
    public func start(_ on: @escaping (KeyEvent) -> Bool) -> Bool {
        guard isTrusted else { return false }
        keyHandler = on
        return true
    }
    public func stop() { keyHandler = nil }
    public var listensToKeys: Bool { keyHandler != nil }
    /// As if the key had been pressed; whether it was taken from macOS.
    public func press(_ key: KeyEvent) -> Bool { keyHandler?(key) ?? false }
}

/// The two protocols that share the scripted Mac need their own names for `watch`.
public final class ScriptedBluetooth: BluetoothSource {
    private let mac: ScriptedControls
    public init(_ mac: ScriptedControls) { self.mac = mac }
    public var permission: Permission { mac.bluetoothPermission }
    public var on: Bool? { mac.bluetoothOn }
    public func devices() -> [BluetoothDevice] { mac.devices() }
    public func connect(_ id: String) -> Bool { mac.connect(id) }
    public func disconnect(_ id: String) -> Bool { mac.disconnect(id) }
    public func watch(_ changed: @escaping (()) -> Void) -> Int { mac.watchBluetooth(changed) }
    public func unwatch(_ token: Int) { mac.unwatch(token) }
}

public final class ScriptedPower: PowerSource {
    private let mac: ScriptedControls
    public init(_ mac: ScriptedControls) { self.mac = mac }
    public func battery() -> Battery? { mac.battery() }
    public func watch(_ changed: @escaping (()) -> Void) -> Int { mac.watchPower(changed) }
    public func unwatch(_ token: Int) { mac.unwatch(token) }
}

public extension Services {
    /// Puts a scripted Mac behind every switch; gives it back so the test can tell it things.
    @discardableResult
    func scriptControls() -> ScriptedControls {
        let mac = ScriptedControls()
        slots["audio"] = mac as AudioSource
        slots["wifi"] = mac as WifiSource
        slots["bluetooth"] = ScriptedBluetooth(mac) as BluetoothSource
        slots["wireless"] = ScriptedWireless(mac) as WirelessSource
        slots["power"] = ScriptedPower(mac) as PowerSource
        slots["appearance"] = mac as AppearanceSource
        slots["keys"] = mac as KeySource
        slots["scripted.controls"] = mac
        return mac
    }
}
