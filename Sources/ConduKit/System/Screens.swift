// What the Mac's screens are like, measured: whether there is a notch and how
// large, how tall the menu bar is and where its menus and icons are. Nothing
// here knows model names. Also whether an app has a screen to itself, and
// whether the Mac is locked.

import AppKit
import ConduCore

public enum Screens {
    public static func id(_ screen: NSScreen) -> String {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        return number.map { String($0.uint32Value) } ?? screen.localizedName
    }

    public static func info(_ screen: NSScreen) -> ScreenInfo {
        let f = screen.frame
        var notchX = 0.0, notchW = 0.0, notchH = 0.0
        // The areas beside the notch are what macOS gives; the notch is what is between them.
        if screen.safeAreaInsets.top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notchX = Double(left.maxX - f.minX)
            notchW = Double(right.minX - left.maxX)
            notchH = Double(screen.safeAreaInsets.top)
            if notchW <= 0 { (notchX, notchW, notchH) = (0, 0, 0) }
        }
        return ScreenInfo(
            id: id(screen), width: Double(f.width), height: Double(f.height), notchX: notchX, notchWidth: notchW,
            notchHeight: notchH, menuBarHeight: Double(max(0, f.maxY - screen.visibleFrame.maxY)),
            scale: Double(screen.backingScaleFactor), isPrimary: screen == NSScreen.screens.first)
    }

    public static func all() -> [(NSScreen, ScreenInfo)] {
        NSScreen.screens.map { ($0, info($0)) }
    }

    /// The screen the pointer is on.
    public static func underPointer() -> NSScreen? {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) }
    }

    /// Whether the Mac is locked: macOS' login window is the app in front.
    public static var locked: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.loginwindow" }

    /// Where macOS' window for emoji is, if it is open: another program's, which takes the keyboard while it is there.
    static func emojiWindow() -> NSRect? {
        let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        for w in list {
            guard let pid = w[kCGWindowOwnerPID as String] as? Int32, let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let y = b["Y"], let width = b["Width"], let height = b["Height"], width > 50,
                  NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.CharacterPaletteIM" else { continue }
            // Quartz counts from the top left of the main screen, AppKit from its bottom left.
            return NSRect(x: x, y: (NSScreen.screens.first?.frame.height ?? 0) - y - height, width: width, height: height)
        }
        return nil
    }

    /// Where the menu bar of the screen with AppKit's `frame` (`bar` points tall) has the menus of the app `pid` and
    /// the icons, from the screen's top left. Only where they are is read, no names. The menus need Accessibility,
    /// and from macOS 27 on the icons too; it is looked at, never asked for. Never on the main thread: an app that hangs holds its answer back.
    /// shortcut: menus are seen where macOS puts them, the menu bar of the screen in use; with several menu bars,
    /// the island on another screen doesn't see them there.
    static func menuBarTaken(app pid: pid_t?, frame: NSRect, mainHeight: CGFloat, bar: Double) -> [Rect] {
        // Quartz and Accessibility count from the top left of the main screen.
        let left = Double(frame.minX), top = Double(mainHeight - frame.maxY)
        var taken: [Rect] = []
        let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        for w in list where w[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.statusWindow)) {
            guard let b = w[kCGWindowBounds as String] as? [String: Double] else { continue }
            taken.append(Rect(x: (b["X"] ?? 0) - left, y: (b["Y"] ?? 0) - top, w: b["Width"] ?? 0, h: b["Height"] ?? 0))
        }
        if Trust.full {
            var seen = pid.flatMap { menuBar(of: $0) }.map(children) ?? []
            // macOS 27 draws the whole menu bar as one window, so the list above has no icon. Who draws it says from
            // where on it is in use: the icons, the button for those that don't fit, and macOS' own indicators.
            if let drawer = menuBarDrawer {
                seen += children(AXUIElementCreateApplication(drawer))
                    .filter { attribute($0, kAXRoleAttribute) as? String == kAXMenuBarRole }
            }
            taken += seen.compactMap(place).map { $0.offset(dx: -left, dy: -top) }
        }
        // Another app's panel at the icons' level is no icon: only what lies in this menu bar counts.
        let strip = Rect(x: 0, y: 0, w: Double(frame.width), h: bar)
        return taken.filter { $0.h <= bar + 1 && $0.intersects(strip) }
    }

    /// Who draws the menu bar as one window: only from macOS 27 on.
    static var menuBarDrawer: pid_t? {
        guard #available(macOS 27.0, *) else { return nil }
        return NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first?.processIdentifier
    }

    /// Whether `menuBarTaken` has the icons in it: from macOS 27 on only with Accessibility.
    static var seesIcons: Bool {
        guard #available(macOS 27.0, *) else { return true }
        return Trust.full
    }

    /// Posted, on the main thread, when something in the menu bar moved: while `menuBarWatch`'s observer is on its run loop.
    static let menuBarMoved = NSNotification.Name("dev.condu.mac.menuBarMoved")

    /// Has macOS tell when what `drawer` draws moves. Needs Accessibility; nil without. Not on the main thread: it asks `drawer`.
    static func menuBarWatch(_ drawer: pid_t) -> AXObserver? {
        var observer: AXObserver?
        guard AXObserverCreate(drawer, { _, _, _, _ in NotificationCenter.default.post(name: Screens.menuBarMoved, object: nil) }, &observer) == .success,
              let o = observer,
              AXObserverAddNotification(o, AXUIElementCreateApplication(drawer), kAXMovedNotification as CFString, nil) == .success
        else { return nil }
        return o
    }

    private static func attribute(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, name as CFString, &value) == .success ? value : nil
    }

    private static func menuBar(of pid: pid_t) -> AXUIElement? {
        guard let bar = attribute(AXUIElementCreateApplication(pid), kAXMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID()
        else { return nil }
        return (bar as! AXUIElement)
    }

    private static func children(_ e: AXUIElement) -> [AXUIElement] { attribute(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }

    private static func place(_ e: AXUIElement) -> Rect? {
        var p = CGPoint.zero, s = CGSize.zero
        guard let at = attribute(e, kAXPositionAttribute), let size = attribute(e, kAXSizeAttribute),
              CFGetTypeID(at) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID(),
              AXValueGetValue(at as! AXValue, .cgPoint, &p), AXValueGetValue(size as! AXValue, .cgSize, &s) else { return nil }
        return Rect(x: Double(p.x), y: Double(p.y), w: Double(s.width), h: Double(s.height))
    }

    /// A rectangle laid out from the screen's top left, as AppKit wants it (from the bottom left of the main screen).
    public static func appKit(_ r: Rect, on screen: NSScreen) -> NSRect {
        let f = screen.frame
        return NSRect(x: f.minX + CGFloat(r.x), y: f.maxY - CGFloat(r.y) - CGFloat(r.h), width: CGFloat(r.w), height: CGFloat(r.h))
    }

    /// Whether an app has `screen` to itself. Only sizes, layers and whose they are is read, no names.
    public static func isFullscreen(_ screen: NSScreen) -> Bool {
        let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        let windows = list.compactMap { w -> SeenWindow? in
            guard let b = w[kCGWindowBounds as String] as? [String: Double], let layer = w[kCGWindowLayer as String] as? Int,
                  let pid = w[kCGWindowOwnerPID as String] as? Int32, pid != ProcessInfo.processInfo.processIdentifier
            else { return nil }
            let rect = Rect(x: b["X"] ?? 0, y: b["Y"] ?? 0, w: b["Width"] ?? 0, h: b["Height"] ?? 0)
            switch layer {
            case 0: return SeenWindow(.app, rect)
            case Int(CGWindowLevelForKey(.mainMenuWindow)): return SeenWindow(.menuBar, rect)
            // The Dock's process draws it, just above the desktop's picture; other apps put moving wallpapers there.
            case Int(CGWindowLevelForKey(.desktopWindow)) + 1:
                return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.dock"
                    ? SeenWindow(.fullscreenBackdrop, rect) : nil
            default: return nil
            }
        }
        // Quartz counts from the top left of the main screen.
        let mainH = NSScreen.screens.first?.frame.height ?? screen.frame.height, f = screen.frame
        let area = Rect(x: Double(f.minX), y: Double(mainH - f.maxY), w: Double(f.width), h: Double(f.height))
        return PresenceRules.isFullscreen(windows, on: area)
    }
}
