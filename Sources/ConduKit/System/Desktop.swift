// The desktop's picture: what each screen shows, and putting another one up.
// Only through NSWorkspace, as any app may: nothing of macOS' own settings
// is written. macOS changes the picture of the Space that is in front; it
// doesn't say, and doesn't let an app change, what other Spaces show.
//
// Also here: cutting a picture to the screen's size and making small cards
// (ImageIO).

import AppKit
import ConduCore
import ImageIO

public protocol Desktop: AnyObject {
    /// What every screen shows now.
    func slots() -> [DeskSlot]
    /// Puts the picture file on one screen; false when macOS didn't take it.
    func set(_ slot: DeskSlot) -> Bool
    /// What the user knows a screen by.
    func name(_ screen: String) -> String
    /// The largest screen's size in pixels: pictures are cut to it.
    var screenSize: PixelSize { get }
    /// What macOS names for every wallpaper that moves: one and the same file, whichever of them it is. So none can be put back.
    /// Nil where there are no such wallpapers (before macOS 14).
    var standIn: String? { get }
    /// Whether an app has a screen to itself. macOS puts a picture only on the Space in front, so one put up now would go
    /// to that app's Space and be gone when it ends.
    var fullscreen: Bool { get }
}

public extension Desktop {
    /// Puts the picture on every screen (or on those of `screens`), filling it; false when one didn't take it.
    func setAll(_ path: String, on screens: [String]? = nil) -> Bool {
        let now = slots().filter { screens?.contains($0.screen) ?? true }
        guard !now.isEmpty else { return false }
        return now.map { set(DeskSlot(screen: $0.screen, path: path)) }.allSatisfy { $0 }
    }
}

public final class MacDesktop: Desktop {
    public init() {}

    public var fullscreen: Bool { NSScreen.screens.contains(where: Screens.isFullscreen) }

    public func slots() -> [DeskSlot] {
        NSScreen.screens.map { s in
            let url = NSWorkspace.shared.desktopImageURL(for: s)
            let options = NSWorkspace.shared.desktopImageOptions(for: s) ?? [:]
            var slot = DeskSlot(screen: Screens.id(s), path: url?.isFileURL == true ? url.map { FileGate.resolved($0).path } ?? "" : "")
            slot.scaling = (options[.imageScaling] as? NSNumber)?.intValue
            slot.clipping = (options[.allowClipping] as? NSNumber)?.boolValue
            return slot
        }
    }

    public func set(_ slot: DeskSlot) -> Bool {
        guard let screen = NSScreen.screens.first(where: { Screens.id($0) == slot.screen }), !slot.path.isEmpty else { return false }
        // A picture of ours fills the screen; the user's own goes back as it was.
        let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
            .imageScaling: NSNumber(value: slot.scaling ?? Int(NSImageScaling.scaleProportionallyUpOrDown.rawValue)),
            .allowClipping: NSNumber(value: slot.clipping ?? true),
        ]
        do {
            try NSWorkspace.shared.setDesktopImageURL(URL(fileURLWithPath: slot.path), for: screen, options: options)
            return true
        } catch {
            Log.debug("macOS didn't take the desktop picture")
            return false
        }
    }

    public func name(_ screen: String) -> String {
        NSScreen.screens.first { Screens.id($0) == screen }?.localizedName ?? ""
    }

    public var screenSize: PixelSize {
        let sizes = NSScreen.screens.map { s -> PixelSize in
            let scale = s.backingScaleFactor
            return PixelSize(max(1, Int((s.frame.width * scale).rounded())), max(1, Int((s.frame.height * scale).rounded())))
        }
        return sizes.max { $0.w * $0.h < $1.w * $1.h } ?? PixelSize(1920, 1080)
    }

    public var standIn: String? {
        guard #available(macOS 14.0, *) else { return nil }
        return FileGate.resolved(URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")).path
    }
}

/// A desktop that is only remembered: what the end-to-end tests get, so the
/// user's real desktop is never changed by a test.
public final class MemoryDesktop: Desktop {
    public var shown: [DeskSlot]
    public var size: PixelSize
    public var standIn: String? = "/System/Moving.heic"
    /// The paths put up, in order.
    public private(set) var sets: [String] = []
    /// Set to make macOS "not take" a picture.
    public var refuses = false
    public var fullscreen = false
    /// As macOS does: after a picture is put up, the old one is still
    /// reported this many times.
    public var lag = 0
    private var late: [DeskSlot]?
    private var stillOld = 0

    public init(_ shown: [DeskSlot] = [DeskSlot(screen: "1", path: "/Library/Desktop Pictures/Example.heic")], size: PixelSize = PixelSize(640, 360)) {
        self.shown = shown
        self.size = size
    }

    public func slots() -> [DeskSlot] {
        if let next = late {
            if stillOld > 0 {
                stillOld -= 1
                return shown
            }
            shown = next
            late = nil
        }
        return shown
    }

    public func set(_ slot: DeskSlot) -> Bool {
        var next = late ?? shown
        guard !refuses, let i = next.firstIndex(where: { $0.screen == slot.screen }) else { return false }
        next[i] = slot
        sets.append(slot.path)
        if lag > 0 {
            late = next
            stillOld = lag
        } else {
            shown = next
            late = nil
        }
        return true
    }

    public func name(_ screen: String) -> String { "Screen \(screen)" }
    public var screenSize: PixelSize { size }
}

public enum PictureTools {
    /// The most pixels a picture may have to be cut: what is downloaded is limited in bytes, but a small file
    /// can unpack to gigabytes.
    public static let mostPixels = 200_000_000

    /// The picture in `data`, cut from its middle to exactly `size` and
    /// written as a JPEG; nil when it is no picture or has more than `mostPixels`.
    public static func cut(_ data: Data, to size: PixelSize, mostPixels: Int = PictureTools.mostPixels) -> Data? {
        guard size.w > 0, size.h > 0, size.w <= 16_384, size.h <= 16_384, let source = CGImageSourceCreateWithData(data as CFData, nil),
              let own = pixelSize(source), own.w <= mostPixels / own.h,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil), image.width > 0, image.height > 0 else { return nil }
        guard let ctx = CGContext(data: nil, width: size.w, height: size.h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let scale = max(Double(size.w) / Double(image.width), Double(size.h) / Double(image.height))
        let w = Double(image.width) * scale, h = Double(image.height) * scale
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: (Double(size.w) - w) / 2, y: (Double(size.h) - h) / 2, width: w, height: h))
        guard let out = ctx.makeImage() else { return nil }
        return jpeg(out, quality: 0.9)
    }

    /// A picture's size in pixels as its properties say; nothing is decoded.
    public static func pixelSize(_ source: CGImageSource, _ index: Int = 0) -> (w: Int, h: Int)? {
        guard CGImageSourceGetCount(source) > index,
              let info = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let w = (info[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let h = (info[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue, w > 0, h > 0 else { return nil }
        return (w, h)
    }

    public static func jpeg(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? data as Data : nil
    }

    /// The picture file made small: at most `side` pixels wide or high.
    public static func small(_ url: URL, side: Int) -> CGImage? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { small($0, side: side) }
    }

    /// The same of a picture that is no file.
    public static func small(_ data: Data, side: Int) -> CGImage? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { small($0, side: side) }
    }

    /// For the tests, which count.
    static var onOpen: (() -> Void)?

    private static func small(_ source: CGImageSource, side: Int) -> CGImage? {
        onOpen?()
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side, kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// The picture file's colours, looked at small: four bytes a pixel (red, green, blue, and one to pass over).
    public static func pixels(_ url: URL, side: Int = WallColours.lookPixels) -> [UInt8]? {
        guard let image = small(url, side: side) else { return nil }
        var out = [UInt8](repeating: 0, count: side * side * 4)
        let drawn: Bool = out.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? out : nil
    }
}

public extension Services {
    var desktop: Desktop { self.get("desktop") { MacDesktop() as Desktop } }
}
