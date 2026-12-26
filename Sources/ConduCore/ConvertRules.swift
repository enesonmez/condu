// The arithmetic and the words of the file converter, without the Mac: how
// big a smaller film is and how many bits a second it gets, how big a PDF
// page is for a picture and a picture for a PDF page, what the files of a
// result with several parts are called, and why something couldn't be
// converted. The work itself is in ConduKit (`System/Convert*.swift`).
//
// The reasons are sentences for the user, in their language. Why something
// failed in detail goes to the log in English, and never with a file's name
// or path: those are the user's.

import Foundation

public extension Tools {
    // MARK: Films

    /// A smaller film's short side, at most.
    static let smallFilmSide = 720

    /// The size of a film of `width` × `height` with its short side at most
    /// 720, upright or lying: its shape is kept, it is never made larger
    /// than it was, and both sides are even (encoders want that).
    static func smallFilm(width: Int, height: Int) -> (width: Int, height: Int) {
        let w = max(width, 1), h = max(height, 1)
        let k = min(1, Double(smallFilmSide) / Double(min(w, h)))
        func even(_ side: Int) -> Int {
            let scaled = Int((Double(side) * k / 2).rounded()) * 2
            // Rounding may go up; a side is never more than it was.
            return max(2, min(scaled, side - side % 2))
        }
        return (even(w), even(h))
    }

    /// Bits a second spent on a film at its usual quality: about what a
    /// good encoder gives a picture of this size at thirty frames a second.
    static func usualFilmRate(width: Int, height: Int) -> Int {
        Int(Double(max(width, 1) * max(height, 1)) * 30 * 0.15)
    }

    /// Bits a second for a film made from `from` (which had `rate`; 0 if it
    /// isn't known) at the size `to`: as many for each point as it had, so
    /// that it does get smaller, and never more than its size usually gets.
    static func smallFilmRate(_ rate: Double, from: (width: Int, height: Int), to: (width: Int, height: Int)) -> Int {
        let points = { (s: (width: Int, height: Int)) in Double(max(s.width, 1)) * Double(max(s.height, 1)) }
        let usual = usualFilmRate(width: to.width, height: to.height)
        guard rate.isFinite, rate > 0 else { return usual }
        let scaled = rate * min(1, points(to) / points(from))
        return max(100_000, min(Int(scaled), usual))
    }

    // MARK: Pages

    /// An A4 sheet's long side in points: pages of pictures print at a usual size.
    static let pageLongSide = 842.0
    /// A PDF page is drawn at this many dots per inch (a point is 1/72 inch).
    static let pageDPI = 200.0
    /// The longest side of a page's picture: posters would fill the memory.
    static let mostPagePixels = 6000

    /// A PDF page's size in points for a picture of `width` × `height`
    /// pixels: the picture's shape, with its long side an A4 sheet's.
    static func pageSize(pictureWidth: Int, pictureHeight: Int) -> (width: Double, height: Double) {
        let w = Double(max(pictureWidth, 1)), h = Double(max(pictureHeight, 1))
        let k = pageLongSide / max(w, h)
        return (w * k, h * k)
    }

    /// The size in pixels of the picture of a page of `width` × `height`
    /// points: 200 dots per inch, and never more than 6000 on its longest side.
    static func pagePixels(width: Double, height: Double) -> (width: Int, height: Int) {
        let w = width.isFinite ? max(width, 0) : 0, h = height.isFinite ? max(height, 0) : 0
        let k = min(pageDPI / 72, Double(mostPagePixels) / max(w, h, 1))
        return (max(1, Int((w * k).rounded())), max(1, Int((h * k).rounded())))
    }

    // MARK: Names

    /// The name of part `index` (from 1) of `count` of a result: "report 01".
    /// As many digits as the count needs, and at least two, so that the
    /// files sort in their order.
    static func partName(_ base: String, _ index: Int, of count: Int) -> String {
        let digits = max(2, String(max(count, 1)).count)
        let number = String(index)
        return base + " " + String(repeating: "0", count: max(0, digits - number.count)) + number
    }

    /// The name of the file a sheet becomes: "prices - May". A sheet may be
    /// called what a file may not; what is left of an empty name is nil.
    static func sheetFileName(_ base: String, _ sheet: String) -> String? {
        let clean = FileGate.cleanName(sheet)
        return clean.isEmpty ? nil : base + " - " + clean
    }

    // MARK: Why it couldn't be converted

    /// Sentences for the user (made with `tr`); see the file's header.
    enum Why {
        public static var unreadablePicture: String { tr("macOS can't read that picture") }
        public static var unwritablePicture: String { tr("That picture couldn't be written") }
        public static var unreadable: String { tr("That file can't be read") }
        public static var unreadablePDF: String { tr("That PDF can't be read") }
        public static var locked: String { tr("That file has a password") }
        public static var noText: String { tr("That PDF has no text") }
        public static var noSound: String { tr("That film has no sound") }
        public static var noMP3: String { tr("macOS can't write MP3") }
        public static var needsOffice: String { tr("Needs LibreOffice (free)") }
        public static var officeFailed: String { tr("LibreOffice couldn't convert that file") }
        public static var officeTooLong: String { tr("LibreOffice took too long") }
        public static var nothingCameOut: String { tr("Nothing came out of that file") }
        public static var cantWriteFolder: String { tr("That folder can't be written to") }
        public static var noRoom: String { tr("There is no room to work in") }
        public static func tooLong(_ pages: Int) -> String { trf("That is more than {} pages", pages) }
        public static var noName: String { tr("That file has no name") }
        public static var notThatFormat: String { tr("This file can't be made into that format") }
        public static var failed: String { tr("This file couldn't be converted") }
    }
}
