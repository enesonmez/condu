// What the Mac's screens are like, measured: whether there is a notch and how
// large, how tall the menu bar is. Nothing here knows model names. Also whether
// an app has a screen to itself, and whether the Mac is locked.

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
        if #available(macOS 12.0, *) {
            // The areas beside the notch are what macOS gives; the notch is what is between them.
            if screen.safeAreaInsets.top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
                notchX = Double(left.maxX - f.minX)
                notchW = Double(right.minX - left.maxX)
                notchH = Double(screen.safeAreaInsets.top)
                if notchW <= 0 { (notchX, notchW, notchH) = (0, 0, 0) }
            }
        }
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        let builtin = number.map { CGDisplayIsBuiltin($0.uint32Value) != 0 } ?? false
        return ScreenInfo(
            id: id(screen), width: Double(f.width), height: Double(f.height), notchX: notchX, notchWidth: notchW,
            notchHeight: notchH, menuBarHeight: Double(max(0, f.maxY - screen.visibleFrame.maxY)),
            scale: Double(screen.backingScaleFactor), isBuiltin: builtin, isPrimary: screen == NSScreen.screens.first)
    }

    public static func all() -> [(NSScreen, ScreenInfo)] {
        NSScreen.screens.map { ($0, info($0)) }
    }

    public static func screen(id wanted: String) -> NSScreen? {
        NSScreen.screens.first { id($0) == wanted }
    }

    /// The screen the pointer is on.
    public static func underPointer() -> NSScreen? {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) }
    }

    /// Whether the Mac is locked: macOS' login window is the app in front.
    public static var locked: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.loginwindow" }

    /// A rectangle laid out from the screen's top left, as AppKit wants it (from the bottom left of the main screen).
    public static func appKit(_ r: Rect, on screen: NSScreen) -> NSRect {
        let f = screen.frame
        return NSRect(x: f.minX + CGFloat(r.x), y: f.maxY - CGFloat(r.y) - CGFloat(r.h), width: CGFloat(r.w), height: CGFloat(r.h))
    }

    /// Whether an app has `screen` to itself: there is no menu bar on it, and a
    /// window covers it. Only sizes and layers are read, no names.
    public static func isFullscreen(_ screen: NSScreen) -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return false }
        // Quartz counts from the top left of the main screen.
        let mainH = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let f = screen.frame
        let area = CGRect(x: f.minX, y: mainH - f.maxY, width: f.width, height: f.height)
        var menuBar = false, covering = false
        let me = ProcessInfo.processInfo.processIdentifier
        for w in list {
            guard let b = w[kCGWindowBounds as String] as? [String: CGFloat], let layer = w[kCGWindowLayer as String] as? Int
            else { continue }
            if let pid = w[kCGWindowOwnerPID as String] as? Int32, pid == me { continue }
            let r = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
            guard r.intersects(area) else { continue }
            if layer == Int(CGWindowLevelForKey(.mainMenuWindow)), r.width >= area.width - 2, r.minY <= area.minY + 1 {
                menuBar = true
            }
            // Under a notch a fullscreen window starts below it.
            if layer == 0, r.width >= area.width - 2, r.maxY >= area.maxY - 2, r.minY <= area.minY + 40,
               r.height >= area.height - 40 {
                covering = true
            }
        }
        return covering && !menuBar
    }
}
