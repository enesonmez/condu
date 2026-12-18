// Documents for the file converter, with AppKit's own readers and writers:
// Word (.docx, .doc), RTF, OpenDocument text and plain text become Word,
// RTF, plain text or a PDF. Everything here gives bytes back; writing them
// is the converter's (`Convert.swift`), through the gate.
//
// Only the formats named here are read, each by its own reader: never HTML
// or a web archive, whose reader may load pictures and styles from the
// internet. A plain text file is read as UTF-8 first, then as whatever the
// system finds it is.
//
// What this loses, plainly: AppKit reads a Word file's text, its fonts,
// sizes, colours, bold and italics, paragraphs, lists and simple tables, but
// not its pictures, drawings, headers and footers, footnotes, columns or
// page layout. A Word file made from a Word file is that text again, not a
// copy of the original's look. A PDF is laid out here with TextKit onto A4
// pages with margins of an inch; nothing is printed, and no view is put on
// the screen.

import AppKit
import ConduCore

enum ConvertDocuments {
    /// An A4 sheet in points, and its margins.
    static let sheet = CGSize(width: 595.28, height: 841.89)
    static let margin: CGFloat = 72
    /// More pages than this are not laid out: a file that would give more is no document to print.
    static let mostPages = 3000

    /// The reader for a file's ending; nil for any other ending.
    static func reader(_ ending: String) -> NSAttributedString.DocumentType? {
        switch ending.lowercased() {
        case "docx", "docm", "dotx": return .officeOpenXML
        case "doc": return .docFormat
        case "rtf": return .rtf
        case "odt": return .openDocument
        case "txt", "text": return .plain
        default: return nil
        }
    }

    /// The document in `url`, or nil if it can't be read.
    static func read(_ url: URL) -> NSAttributedString? {
        guard let type = reader(url.pathExtension) else { return nil }
        if type == .plain {
            guard let text = plainText(url) else { return nil }
            let font = NSFont(name: "Helvetica", size: 12) ?? NSFont.systemFont(ofSize: 12)
            return NSAttributedString(string: text, attributes: [.font: font])
        }
        return try? NSAttributedString(url: url, options: [.documentType: type], documentAttributes: nil)
    }

    /// A text file's words: UTF-8 if they are, otherwise as the system reads them.
    static func plainText(_ url: URL) -> String? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        if let text = String(data: data, encoding: .utf8) { return text }
        var text: NSString?
        let found = NSString.stringEncoding(for: data, encodingOptions: [.allowLossyKey: false], convertedString: &text,
                                            usedLossyConversion: nil)
        return found != 0 ? text as String? : nil
    }

    /// The document as Word, RTF or plain text (UTF-8).
    static func write(_ text: NSAttributedString, as to: ConvertTo) -> Data? {
        let all = NSRange(location: 0, length: text.length)
        switch to {
        case .docx: return try? text.data(from: all, documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML])
        case .rtf: return try? text.data(from: all, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        case .txt: return Data(text.string.utf8)
        default: return nil
        }
    }

    /// The document laid out onto A4 pages, as a PDF; nil if it couldn't
    /// be, or if `stop` was set while it was.
    static func pdf(_ text: NSAttributedString, stop: StopFlag) -> Data? {
        let storage = NSTextStorage(attributedString: text)
        let layout = NSLayoutManager()
        layout.allowsNonContiguousLayout = false
        storage.addLayoutManager(layout)
        let room = CGSize(width: sheet.width - 2 * margin, height: sheet.height - 2 * margin)

        // A container for each page, until every glyph has a place.
        var pages: [NSTextContainer] = []
        repeat {
            if stop.isSet { return nil }
            let container = NSTextContainer(size: room)
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
            pages.append(container)
            let range = layout.glyphRange(for: container)
            // Nothing fits on an empty page (a picture larger than it): no more pages would help.
            if range.length == 0, layout.numberOfGlyphs > 0, pages.count > 1 {
                pages.removeLast()
                break
            }
        } while NSMaxRange(layout.glyphRange(for: pages[pages.count - 1])) < layout.numberOfGlyphs && pages.count < mostPages

        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else { return nil }
        let before = NSGraphicsContext.current
        defer { NSGraphicsContext.current = before }
        for container in pages {
            if stop.isSet {
                ctx.closePDF()
                return nil
            }
            var box = CGRect(origin: .zero, size: sheet)
            ctx.beginPage(mediaBox: &box)
            ctx.saveGState()
            // TextKit draws from the top left corner down.
            ctx.translateBy(x: 0, y: sheet.height)
            ctx.scaleBy(x: 1, y: -1)
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
            let glyphs = layout.glyphRange(for: container)
            let origin = CGPoint(x: margin, y: margin)
            layout.drawBackground(forGlyphRange: glyphs, at: origin)
            layout.drawGlyphs(forGlyphRange: glyphs, at: origin)
            NSGraphicsContext.current = nil
            ctx.restoreGState()
            ctx.endPage()
        }
        ctx.closePDF()
        return data as Data
    }
}
