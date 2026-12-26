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
    /// A text that would give more pages than this is refused: it is no document to print.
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

    /// Gives the layout manager a page whenever it has filled the last one. Asked for its glyphs page by page
    /// instead, it goes through all the pages there are each time: 1600 of them took two minutes.
    private final class Pages: NSObject, NSLayoutManagerDelegate {
        private let most: Int, stop: StopFlag
        private var reached = 0

        init(_ layout: NSLayoutManager, most: Int, stop: StopFlag) {
            (self.most, self.stop) = (most, stop)
            super.init()
            layout.delegate = self
            add(to: layout)
        }

        private func add(to layout: NSLayoutManager) {
            let container = NSTextContainer(size: CGSize(width: sheet.width - 2 * margin, height: sheet.height - 2 * margin))
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
        }

        func layoutManager(_ layout: NSLayoutManager, didCompleteLayoutFor container: NSTextContainer?, atEnd: Bool) {
            guard !atEnd, let full = container, layout.textContainers.count < most, !stop.isSet else { return }
            // Nothing new fitted on an empty page (letters larger than it, a table's row that is): no more pages would help.
            let end = NSMaxRange(layout.glyphRange(for: full))
            guard end > reached else { return }
            reached = end
            add(to: layout)
        }
    }

    /// The document laid out onto A4 pages, as a PDF; a failure says why it couldn't be. What this doesn't notice:
    /// of a table's row that is taller than a page TextKit may leave words out.
    static func pdf(_ text: NSAttributedString, stop: StopFlag, most: Int = mostPages) throws -> Data {
        let storage = NSTextStorage(attributedString: text)
        let layout = NSLayoutManager()
        layout.allowsNonContiguousLayout = false
        storage.addLayoutManager(layout)
        let pages = Pages(layout, most: most, stop: stop)
        // (The layout manager doesn't hold its delegate.)
        withExtendedLifetime(pages) { layout.ensureLayout(forCharacterRange: NSRange(location: 0, length: storage.length)) }
        if stop.isSet { throw ConvertStopped() }
        let count = layout.numberOfGlyphs
        guard count == 0 || layout.textContainer(forGlyphAt: count - 1, effectiveRange: nil, withoutAdditionalLayout: true) != nil else {
            throw ConvertFailure(layout.textContainers.count >= most ? Tools.Why.tooLong(most) : Tools.Why.failed)
        }

        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else { throw ConvertFailure(Tools.Why.failed) }
        let before = NSGraphicsContext.current
        defer { NSGraphicsContext.current = before }
        var next = 0
        repeat {
            if stop.isSet {
                ctx.closePDF()
                throw ConvertStopped()
            }
            // The glyphs of the page the next one is on; a text without any is one empty page.
            var glyphs = NSRange()
            if count > 0 { layout.textContainer(forGlyphAt: next, effectiveRange: &glyphs, withoutAdditionalLayout: true) }
            var box = CGRect(origin: .zero, size: sheet)
            ctx.beginPage(mediaBox: &box)
            ctx.saveGState()
            // TextKit draws from the top left corner down.
            ctx.translateBy(x: 0, y: sheet.height)
            ctx.scaleBy(x: 1, y: -1)
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
            let origin = CGPoint(x: margin, y: margin)
            layout.drawBackground(forGlyphRange: glyphs, at: origin)
            layout.drawGlyphs(forGlyphRange: glyphs, at: origin)
            NSGraphicsContext.current = nil
            ctx.restoreGState()
            ctx.endPage()
            next = NSMaxRange(glyphs)
        } while next > 0 && next < count
        ctx.closePDF()
        return data as Data
    }
}
