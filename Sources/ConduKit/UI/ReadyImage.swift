// A picture made ready to be shown at one size: an app's icon, a cover, a wallpaper's
// small picture. Drawn as it comes, it was opened, converted and scaled anew at every
// draw, 60 times a second while a list glides: 60% of the work in Search.

import AppKit
import ObjectiveC

final class ReadyImage {
    private struct Key: Hashable {
        let w: Int, h: Int, fit: Bool
    }

    private var made: [Key: CGImage] = [:]
    /// Shown at more sizes than this at once it is not: more are left from an island that was resized.
    private static let most = 3
    private static var held = 0

    /// `img` in `w` by `h` pixels: all of it (`fit`), or so that it fills them. Kept with the picture itself, and gone with it.
    static func of(_ img: NSImage, w: Int, h: Int, fit: Bool) -> CGImage? {
        let own = objc_getAssociatedObject(img, &held) as? ReadyImage ?? {
            let new = ReadyImage()
            objc_setAssociatedObject(img, &held, new, .OBJC_ASSOCIATION_RETAIN)
            return new
        }()
        let key = Key(w: w, h: h, fit: fit)
        if let have = own.made[key] { return have }
        guard let image = make(img, w, h, fit) else { return nil }
        if own.made.count >= most { own.made.removeAll() }
        own.made[key] = image
        return image
    }

    private static func make(_ img: NSImage, _ w: Int, _ h: Int, _ fit: Bool) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let size = img.size, sx = CGFloat(w) / size.width, sy = CGFloat(h) / size.height, scale = fit ? min(sx, sy) : max(sx, sy)
        let to = CGRect(x: (CGFloat(w) - size.width * scale) / 2, y: (CGFloat(h) - size.height * scale) / 2, width: size.width * scale, height: size.height * scale)
        ctx.interpolationQuality = .high
        let before = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        img.draw(in: to, from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.current = before
        return ctx.makeImage()
    }
}
