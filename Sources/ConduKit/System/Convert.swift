// Files into other formats, for the Tools tab, with what macOS itself can
// read and write: ImageIO for pictures, AVFoundation for sound and video,
// Core Graphics and PDFKit for PDFs, AppKit's own readers for Word, RTF,
// OpenDocument and plain text. Spreadsheets and presentations are converted
// by LibreOffice (started through `Run.swift`) and only if it is installed.
//
// What holds for every conversion: the original is only read; the new file
// is made in a work folder of Condu's own (`FileGate.workFolder`) and then
// handed over with `FileGate.deliver`, which never writes over anything; and
// nothing is asked of the internet.

import ConduCore
import Foundation

public protocol Converter: AnyObject {
    /// Whether LibreOffice is there, for spreadsheets and presentations. Looked up each time; starts nothing.
    var hasOffice: Bool { get }
    /// Converts `files` (full paths, all of `kind`) one after another; several
    /// pictures into `.pdf` become one PDF. A file that can't be converted
    /// doesn't keep the others from it. Each result goes beside its original,
    /// or into `folder` when one is given (a folder the user chose).
    /// `progress` is told how far the whole job is (0 to 1), from the thread
    /// the work runs on. Never call this on the main thread: it waits.
    func convert(_ files: [String], kind: FileKind, to: ConvertTo, into folder: URL?, stop: StopFlag,
                 progress: @escaping (Double) -> Void) -> ConvertOutcome
}
