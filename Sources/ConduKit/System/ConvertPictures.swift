// Pictures for the file converter, with ImageIO and Core Graphics: a picture
// file read upright at its full size, a picture written as PNG, JPEG, HEIC,
// TIFF or BMP, several pictures as the pages of one PDF, and the pages of a
// PDF drawn as pictures. Everything here gives bytes back; writing them is
// the converter's (`Convert.swift`), through the gate.
//
// What is lost on purpose: a picture's own data (camera, place, date) is
// not carried into the new file, and its orientation is applied to the
// pixels instead of written down. An animated GIF gives its first frame,
// a TIFF of several pages (a scan) all of them.

import AppKit
import ConduCore
import ImageIO

enum ConvertPictures {
    /// ImageIO's names for the formats a picture can be written in.
    static func type(_ to: ConvertTo) -> String? {
        switch to {
        case .png: return "public.png"
        case .jpg: return "public.jpeg"
        case .heic: return "public.heic"
        case .tiff: return "public.tiff"
        case .bmp: return "com.microsoft.bmp"
        default: return nil
        }
    }

    /// Whether this Mac can write `type` (HEIC needs a Mac that has the encoder).
    static func canWrite(_ type: String) -> Bool {
        (CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []).contains(type)
    }

    /// How many pictures are wanted of the file: every page of a scan (TIFF), only the first of any other, which may be one that moves.
    static func count(_ url: URL) -> Int {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetType(source) as String? == "public.tiff" else { return 1 }
        let count = CGImageSourceGetCount(source)
        if count == 2 {
            // One picture for both kinds of screen, as AppKit writes it: the second has twice the pixels, and is as large.
            let sizes = (0..<2).compactMap { PictureTools.pixelSize(source, $0) }
            let dots = (0..<2).map { ((CGImageSourceCopyPropertiesAtIndex(source, $0, nil) as? [CFString: Any])?[kCGImagePropertyDPIWidth] as? NSNumber)?.intValue ?? 72 }
            if sizes.count == 2, dots.sorted() == [72, 144], sizes[0].w * dots[1] == sizes[1].w * dots[0], sizes[0].h * dots[1] == sizes[1].h * dots[0] { return 1 }
        }
        return max(1, count)
    }

    /// Picture `index` in `url` as it is meant to be seen (its orientation
    /// applied) at its full size. Nil when it can't be read or has more than
    /// `PictureTools.mostPixels`.
    static func read(_ url: URL, _ index: Int = 0) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let (w, h) = PictureTools.pixelSize(source, index), w <= PictureTools.mostPixels / h else { return nil }
        let info = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let orientation = (info?[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        if orientation == 1 {
            return CGImageSourceCreateImageAtIndex(source, index, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        }
        // A "thumbnail" as large as the picture is the picture, turned upright.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(w, h), kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
    }

    /// The colour space a picture is drawn again in: its own if it is one of red, green and blue.
    static func space(of image: CGImage) -> CGColorSpace {
        if let own = image.colorSpace, own.model == .rgb { return own }
        return CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    /// The picture on white, without transparency: for JPEG and for the pages of a PDF.
    static func onWhite(_ image: CGImage) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space(of: image), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let all = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fill(all)
        ctx.draw(image, in: all)
        return ctx.makeImage()
    }

    /// The picture as a file of `type`; nil if it couldn't be written.
    static func encode(_ image: CGImage, as type: String, quality: Double = 0.9) -> Data? {
        var image = image
        if type == "public.jpeg", let flat = onWhite(image) { image = flat }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, type as CFString, 1, nil) else { return nil }
        let lossy = type == "public.jpeg" || type == "public.heic"
        CGImageDestinationAddImage(dest, image, (lossy ? [kCGImageDestinationLossyCompressionQuality: quality] : [:]) as CFDictionary)
        return CGImageDestinationFinalize(dest) && data.length > 0 ? data as Data : nil
    }

    /// A PDF made a picture at a time: a page each in its picture's shape (the
    /// long side an A4 sheet's), every picture kept as a JPEG: Core Graphics
    /// puts the JPEG's own bytes into the file, so it isn't stored as raw
    /// pixels. Only those JPEGs are held in memory, never the pictures
    /// themselves, so that a hundred photos need no more room than one.
    final class PDFPages {
        private let data = NSMutableData()
        private let ctx: CGContext

        init?() {
            guard let consumer = CGDataConsumer(data: data as CFMutableData),
                  let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else { return nil }
            self.ctx = ctx
        }

        /// Adds `image` as the next page; false if it couldn't be made one.
        func add(_ image: CGImage) -> Bool {
            guard let jpeg = encode(image, as: "public.jpeg"), let provider = CGDataProvider(data: jpeg as CFData),
                  let page = CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
            else { return false }
            let size = Tools.pageSize(pictureWidth: image.width, pictureHeight: image.height)
            var box = CGRect(x: 0, y: 0, width: size.width, height: size.height)
            ctx.beginPage(mediaBox: &box)
            ctx.draw(page, in: box)
            ctx.endPage()
            return true
        }

        func finish() -> Data {
            ctx.closePDF()
            return data as Data
        }
    }

    /// Page `index` (from 1) of `pdf` as a picture: on white, upright as the
    /// page says it is shown, only what its crop box holds, at 200 dots per
    /// inch (`Tools.pagePixels`).
    static func page(_ pdf: CGPDFDocument, _ index: Int) -> CGImage? {
        guard let page = pdf.page(at: index) else { return nil }
        let box = page.getBoxRect(.cropBox)
        let turned = (page.rotationAngle % 360 + 360) % 360
        let shown = turned == 90 || turned == 270 ? CGSize(width: box.height, height: box.width) : box.size
        let px = Tools.pagePixels(width: Double(shown.width), height: Double(shown.height))
        guard shown.width > 0, shown.height > 0,
              let ctx = CGContext(data: nil, width: px.width, height: px.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: px.width, height: px.height))
        ctx.interpolationQuality = .high
        ctx.scaleBy(x: CGFloat(px.width) / shown.width, y: CGFloat(px.height) / shown.height)
        let room = CGRect(origin: .zero, size: shown)
        ctx.clip(to: room)
        // Into a room of exactly the shown size nothing is scaled: this only turns the page and moves its crop box to the corner.
        ctx.concatenate(page.getDrawingTransform(.cropBox, rect: room, rotate: 0, preserveAspectRatio: true))
        ctx.drawPDFPage(page)
        return ctx.makeImage()
    }

    /// Opens a PDF for drawing; a locked one is tried with no password
    /// (many are locked only against changes). Nil with the reason why not.
    static func open(_ pdf: CGPDFDocument?) -> (CGPDFDocument?, String) {
        guard let pdf = pdf, pdf.numberOfPages > 0 || pdf.isEncrypted else { return (nil, Tools.Why.unreadablePDF) }
        if !pdf.isUnlocked, !pdf.unlockWithPassword("") { return (nil, Tools.Why.locked) }
        guard pdf.numberOfPages > 0 else { return (nil, Tools.Why.unreadablePDF) }
        return (pdf, "")
    }
}
