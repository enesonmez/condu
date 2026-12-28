// The volume keys and Caps Lock, through an event tap: a gate in the way
// macOS' events take, which the user allows under Accessibility.
//
// A gate that can take events away is dangerous once the permission is gone.
// macOS still sends the events through it, refuses what comes out ("Sender is
// prohibited from synthesizing events"), and no click or key reaches any app
// until this process ends: on 2026-12-20 a Mac had to be restarted for it. So
//
// - while the gate stands, the permission is looked up every second, by a
//   timer, which runs when no event comes through any more;
// - without it the gate is torn down, not only switched off: macOS may refuse
//   to switch it, but can't keep one whose port is gone;
// - a gate macOS switched off is switched on again only with the permission;
// - Caps Lock, which is never taken, comes through a tap of its own that only
//   listens and can hold nothing up.
//
// macOS 27.3 counts whatever a tap that can take events hands on as sent by
// Condu, and says so in the menu bar. That happens at mouse clicks too: macOS
// sends an event of the media keys' kind with them, and a tap can't ask for one
// without the other.

import AppKit
import ConduCore

public enum Trust {
    /// Whether the user gave Condu Accessibility, for all apps. Looks, never asks.
    /// From macOS 27.3 on it can be given for some apps only, and `AXIsProcessTrusted` says yes to that too: not
    /// enough for a gate every app's events go through.
    static var full: Bool {
        // First the old question: its "no" is known to come at once when the permission is taken back.
        guard AXIsProcessTrusted() else { return false }
        // The SDK that knows the new one comes with this compiler (Xcode 27.3); GitHub's Macs have older ones.
        #if compiler(>=6.4.4)
        if #available(macOS 27.3, *) {
            return AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionTargetBundleIdentifier: kAXTrustedCheckTargetAllApplications] as CFDictionary)
        }
        #endif
        return true
    }
}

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
    /// doesn't act on it, and doesn't show its own popup). `taking`: the volume
    /// keys, which can be taken; `capsLock`: it, which can't. False when not trusted. `lost` is called when the
    /// permission went away meanwhile; listening has then ended by itself.
    func start(taking: Bool, capsLock: Bool, _ on: @escaping (KeyEvent) -> Bool, lost: @escaping () -> Void) -> Bool
    func stop()
}

/// The gate itself, so that a test can stand one in: a real one needs the permission.
protocol KeyTap: AnyObject {
    func switchOn()
    /// Gone for good, whatever macOS allows by now.
    func tearDown()
}

public final class MacKeys: KeySource {
    /// How often the permission is looked up while the gate stands: as long as a Mac may be without its clicks.
    static let looksEvery: TimeInterval = 1

    typealias Seen = (CGEventType, CGEvent) -> Bool
    private let look: () -> Bool
    private let make: (_ taking: Bool, _ seen: @escaping Seen) -> KeyTap?
    /// The gate that can take the volume keys and the one that only listens for Caps Lock, each only if wanted.
    private var taps: [KeyTap] = []
    private var guarding: Timer?
    private var handler: ((KeyEvent) -> Bool)?
    private var lost: (() -> Void)?
    /// macOS' numbers for the keys on the top row.
    private static let soundUp = 0, soundDown = 1, mute = 7
    /// macOS' number for the kind of event those keys send.
    fileprivate static let systemDefined: UInt32 = 14

    public convenience init() {
        self.init(trusted: { Trust.full }, tap: { EventTap(taking: $0, $1) })
    }

    init(trusted: @escaping () -> Bool, tap: @escaping (_ taking: Bool, _ seen: @escaping Seen) -> KeyTap?) {
        look = trusted
        make = tap
    }

    deinit { stop() }

    public var trusted: Bool { look() }

    public func start(taking: Bool, capsLock: Bool, _ on: @escaping (KeyEvent) -> Bool, lost: @escaping () -> Void) -> Bool {
        stop()
        guard trusted else { return false }
        for takes in (taking ? [true] : []) + (capsLock ? [false] : []) {
            guard let made = make(takes, { [weak self] in self?.seen($0, $1) ?? false }) else {
                stop()
                return false
            }
            taps.append(made)
        }
        handler = on
        self.lost = lost
        guarding = Timer.main(MacKeys.looksEvery, repeats: true, tolerance: MacKeys.looksEvery / 5) { [weak self] _ in
            self?.check()
        }
        taps.forEach { $0.switchOn() }
        return true
    }

    public func stop() {
        guarding?.invalidate()
        guarding = nil
        taps.forEach { $0.tearDown() }
        taps = []
        handler = nil
        lost = nil
        taken = []
    }

    /// Is the permission still there? If not, the gate goes at once. (Internal, for the tests.)
    @discardableResult
    func check() -> Bool {
        guard !taps.isEmpty else { return false }
        guard !trusted else { return true }
        let tell = lost
        stop()
        Log.debug("keys: Accessibility was taken back, the tap is gone")
        tell?()
        return false
    }

    /// True when the key was taken and macOS should not see it. (Internal, for the tests.)
    func seen(_ type: CGEventType, _ event: CGEvent) -> Bool {
        // macOS switches a tap off when it was slow once: on again, but only while it is allowed.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if check() { taps.forEach { $0.switchOn() } }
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

/// macOS' own event tap, on the main thread. Nil when macOS doesn't give one.
private final class EventTap: KeyTap {
    private let seen: MacKeys.Seen
    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    init?(taking: Bool, _ seen: @escaping MacKeys.Seen) {
        self.seen = seen
        let mask = CGEventMask(1) << (taking ? MacKeys.systemDefined : CGEventType.flagsChanged.rawValue)
        let me = Unmanaged.passUnretained(self).toOpaque()
        port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: taking ? .defaultTap : .listenOnly, eventsOfInterest: mask,
                                 callback: { _, type, event, context in
                                     guard let context = context else { return Unmanaged.passUnretained(event) }
                                     let tap = Unmanaged<EventTap>.fromOpaque(context).takeUnretainedValue()
                                     return tap.seen(type, event) ? nil : Unmanaged.passUnretained(event)
                                 }, userInfo: me)
        guard let port = port else { return nil }
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        if let s = source { CFRunLoopAddSource(CFRunLoopGetMain(), s, .commonModes) }
    }

    func switchOn() {
        if let p = port { CGEvent.tapEnable(tap: p, enable: true) }
    }

    func tearDown() {
        guard let p = port else { return }
        CGEvent.tapEnable(tap: p, enable: false)
        // The port going is what macOS can't refuse: a tap without one is no tap.
        CFMachPortInvalidate(p)
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        source = nil
        port = nil
    }

    deinit { tearDown() }
}
