// Which app is in front, for Screen time. macOS tells when another app
// comes to the front and when the Mac sleeps or wakes, so nothing has to be
// asked for in a loop; how long nobody touched keys or mouse, and whether
// something keeps the screen on, are asked at each look. Only the app's
// name and where it is are read: no window, no title, nothing typed.

import AppKit
import ConduCore
import IOKit.pwr_mgt

public enum UsageEvent {
    /// Another app came to the front.
    case front
    /// The Mac sleeps, the screen went off or another user took over.
    case away
    case back
}

public protocol UsageSource: AnyObject {
    /// The app in front; nil for the login window and the like.
    func front() -> FrontApp?
    /// The names of the apps that run and have a place in the Dock.
    func running() -> [String]
    /// How long no key or mouse was touched.
    var idleMs: Int { get }
    /// Something keeps the screen on: a video, a call.
    var playing: Bool { get }
    /// Calls `changed` on the main thread until `unwatch`.
    func watch(_ changed: @escaping (UsageEvent) -> Void)
    func unwatch()
}

public final class MacUsage: UsageSource {
    private var observers: [NSObjectProtocol] = []
    /// No app is "used" while these are in front.
    private static let notApps: Set<String> = ["com.apple.loginwindow", "com.apple.ScreenSaver.Engine", FileGate.bundleID]

    public init() {}

    public func front() -> FrontApp? {
        guard let app = NSWorkspace.shared.frontmostApplication, let name = app.localizedName, !name.isEmpty,
              !MacUsage.notApps.contains(app.bundleIdentifier ?? "") else { return nil }
        return FrontApp(name: name, path: app.bundleURL?.path ?? "")
    }

    public func running() -> [String] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap { $0.localizedName }
    }

    public var idleMs: Int {
        guard let any = CGEventType(rawValue: ~0) else { return 0 }
        let s = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
        return s.isFinite && s > 0 ? Int(min(s, 86_400) * 1000) : 0
    }

    public var playing: Bool {
        var status: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess, let dict = status?.takeRetainedValue() as? [String: Any] else { return false }
        return ((dict["PreventUserIdleDisplaySleep"] as? NSNumber)?.intValue ?? 0) > 0
    }

    public func watch(_ changed: @escaping (UsageEvent) -> Void) {
        unwatch()
        let ws = NSWorkspace.shared.notificationCenter
        func on(_ name: NSNotification.Name, _ event: UsageEvent) -> NSObjectProtocol {
            ws.addObserver(forName: name, object: nil, queue: .main) { _ in changed(event) }
        }
        observers = [
            on(NSWorkspace.didActivateApplicationNotification, .front),
            on(NSWorkspace.willSleepNotification, .away), on(NSWorkspace.screensDidSleepNotification, .away),
            on(NSWorkspace.sessionDidResignActiveNotification, .away),
            on(NSWorkspace.didWakeNotification, .back), on(NSWorkspace.screensDidWakeNotification, .back),
            on(NSWorkspace.sessionDidBecomeActiveNotification, .back),
        ]
    }

    public func unwatch() {
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
    }
}

/// What the tests say is in front: no real app's name is ever read by a test.
public final class ScriptedUsage: UsageSource {
    public var app: FrontApp?
    public var apps: [String] = []
    public var idleMs = 0
    public var playing = false
    private var changed: ((UsageEvent) -> Void)?

    public init() {}

    public func front() -> FrontApp? { app }
    public func running() -> [String] { apps }
    public func watch(_ changed: @escaping (UsageEvent) -> Void) { self.changed = changed }
    public func unwatch() { changed = nil }

    /// As if macOS had said so.
    public func say(_ event: UsageEvent) { changed?(event) }
    public var watched: Bool { changed != nil }
}

public extension Services {
    var usage: UsageSource { self.get("usage") { MacUsage() as UsageSource } }
}
