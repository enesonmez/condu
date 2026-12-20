// Bluetooth devices coming and going, seen without the Bluetooth permission:
// a keyboard or a mouse is in macOS' public list of hardware (the I/O
// Registry), headphones and speakers are sound devices of Core Audio, and
// both say what they are connected through. Neither makes macOS ask.
//
// So the popup can say that something connected while macOS gives Condu no
// names. It says only that: names are what the permission is for, so none is
// read here. What else there is (a phone, a watch) doesn't show in either
// place and is not seen. Once the permission is there, `MacBluetooth` takes
// over (`SystemPopups`).

import AppKit
import ConduCore
import CoreAudio
import IOKit

public protocol WirelessSource: AnyObject {
    /// A mark for each device connected over Bluetooth, good only for telling
    /// one look from the next. Never shown, kept or logged.
    func connected() -> Set<String>
    /// Calls `changed` on the main thread; gives back what `unwatch` takes.
    func watch(_ changed: @escaping (()) -> Void) -> Int
    func unwatch(_ token: Int)
}

public final class MacWireless: WirelessSource {
    private let watchers = Watchers<Void>()
    private var port: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []
    private var ear: AudioEar?
    private var settling: Timer?
    /// A headset arrives in several parts, and one that changes how it sends
    /// sound may leave and come back: looked at once that is over.
    private static let settles = 0.8

    public init() {}

    public func connected() -> Set<String> { hardware().union(sound()) }

    /// The same device has the same mark in both lists, so a headset with buttons counts once.
    static func mark(_ id: String) -> String { id.lowercased().replacingOccurrences(of: ":", with: "-") }

    private func hardware() -> Set<String> {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMasterPortDefault, IOServiceMatching("IOHIDDevice"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var out: Set<String> = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func text(_ key: String) -> String? {
                let value = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
                return value?.isEmpty == false ? value : nil
            }
            // "Bluetooth" or "Bluetooth Low Energy".
            guard text("Transport")?.hasPrefix("Bluetooth") == true else { continue }
            var number: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &number)
            out.insert(MacWireless.mark(text("SerialNumber") ?? text("PhysicalDeviceUniqueID") ?? "\(number)"))
        }
        return out
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
    }

    private func sound() -> Set<String> {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var a = MacWireless.address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        var out: Set<String> = []
        for id in ids {
            var transport: UInt32 = 0
            var n = UInt32(MemoryLayout<UInt32>.size)
            var t = MacWireless.address(kAudioDevicePropertyTransportType)
            guard AudioObjectGetPropertyData(id, &t, 0, nil, &n, &transport) == noErr,
                  transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE else { continue }
            var uid: Unmanaged<CFString>?
            var m = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            var u = MacWireless.address(kAudioDevicePropertyDeviceUID)
            guard AudioObjectGetPropertyData(id, &u, 0, nil, &m, &uid) == noErr, let text = uid?.takeRetainedValue() as String? else { continue }
            // The microphone and the speakers of one headset are two devices: "…:input", "…:output".
            let device = [":input", ":output"].first { text.hasSuffix($0) }.map { String(text.dropLast($0.count)) } ?? text
            out.insert(MacWireless.mark(device))
        }
        return out
    }

    public func watch(_ changed: @escaping (()) -> Void) -> Int {
        let token = watchers.add(changed)
        if port == nil { listen() }
        return token
    }

    public func unwatch(_ token: Int) {
        watchers.remove(token)
        if watchers.isEmpty { deafen() }
    }

    private func listen() {
        ear = AudioEar(AudioObjectID(kAudioObjectSystemObject), MacWireless.address(kAudioHardwarePropertyDevices)) { [weak self] in self?.settle() }
        guard let p = IONotificationPortCreate(kIOMasterPortDefault) else { return }
        port = p
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(p).takeUnretainedValue(), .commonModes)
        // (On the main thread, which is also where `deafen` ends it: never called for a listener that is gone.)
        let heard: IOServiceMatchingCallback = { who, iterator in
            MacWireless.drain(iterator)
            if let who = who { Unmanaged<MacWireless>.fromOpaque(who).takeUnretainedValue().settle() }
        }
        for what in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            guard IOServiceAddMatchingNotification(p, what, IOServiceMatching("IOHIDDevice"), heard, Unmanaged.passUnretained(self).toOpaque(),
                                                   &iterator) == KERN_SUCCESS else { continue }
            // Nothing more is told until what is there already was gone through.
            MacWireless.drain(iterator)
            iterators.append(iterator)
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }

    private func settle() {
        settling?.invalidate()
        let t = Timer(timeInterval: MacWireless.settles, repeats: false) { [weak self] _ in
            self?.settling = nil
            self?.watchers.tell(())
        }
        RunLoop.main.add(t, forMode: .common)
        settling = t
    }

    private func deafen() {
        settling?.invalidate()
        settling = nil
        ear?.stop()
        ear = nil
        iterators.forEach { IOObjectRelease($0) }
        iterators = []
        if let p = port { IONotificationPortDestroy(p) }
        port = nil
    }

    deinit { deafen() }
}

public extension Services {
    var wireless: WirelessSource { self.get("wireless") { MacWireless() as WirelessSource } }
}

/// The scripted Mac's (`ScriptedControls`) paired devices, without their names.
public final class ScriptedWireless: WirelessSource {
    private let mac: ScriptedControls
    public init(_ mac: ScriptedControls) { self.mac = mac }
    public func connected() -> Set<String> { Set(mac.paired.filter { $0.connected }.map { $0.id }) }
    public func watch(_ changed: @escaping (()) -> Void) -> Int { mac.watchWireless(changed) }
    public func unwatch(_ token: Int) { mac.unwatch(token) }
}
