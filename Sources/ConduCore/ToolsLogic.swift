// The Tools tab without the Mac: what kinds of files there are, what each
// can be made into, how new files are named, and what the tab says. Nothing
// here reads or writes a file; the work itself is in ConduKit
// (`System/Convert.swift`, `System/Capture.swift`).
//
// Two things hold for every conversion and are tested here and there: the
// original is only ever read, and no file is ever overwritten: a new one
// gets a name nothing has yet ("report.pdf", "report 2.pdf").

import Foundation

/// What a file is, by its ending: files of one kind are converted together.
public enum FileKind: String, CaseIterable, Equatable {
    case picture, sound, video, document, pdf, sheet, slides

    /// Sheets and slides are converted by LibreOffice, if it is there; nothing in macOS reads them.
    public var needsOffice: Bool { self == .sheet || self == .slides }
}

/// What a file can be made into.
public enum ConvertTo: String, CaseIterable, Equatable {
    case png, jpg, heic, tiff, bmp, pdf
    case mp4
    /// A smaller film: 720 lines.
    case mp4Small
    case m4a, wav, flac
    /// Shown, but macOS can't write it (it has no MP3 encoder): see `Tools.unavailable`.
    case mp3
    case docx, rtf, txt
    case xlsx
    /// A file for each sheet.
    case csv
    case pptx

    /// The new file's ending, without the dot.
    public var ending: String {
        switch self {
        case .mp4Small: return "mp4"
        default: return rawValue
        }
    }
}

/// How a conversion went.
public struct ConvertOutcome: Equatable {
    /// The files (or folders) that were made, as paths.
    public var made: [String] = []
    /// The files that couldn't be converted.
    public var failed: [String] = []
    /// Why the first of them couldn't: a sentence ready to show, in the user's language (made with `tr`).
    public var why = ""
    /// The user stopped it.
    public var stopped = false
    /// Nothing could be put beside the original (a folder that can't be written to): another folder may do.
    public var needsFolder = false

    public init(made: [String] = [], failed: [String] = [], why: String = "", stopped: Bool = false, needsFolder: Bool = false) {
        self.made = made
        self.failed = failed
        self.why = why
        self.stopped = stopped
        self.needsFolder = needsFolder
    }
}

/// A screenshot of an area or window the user picks, or of the whole screen.
public enum ShotMode: String, Equatable {
    case area, screen
}

/// Says "stop" to work that runs on another thread.
public final class StopFlag {
    private let lock = NSLock()
    private var stopped = false

    public init() {}

    public var isSet: Bool {
        lock.lock()
        defer { lock.unlock() }
        return stopped
    }

    public func set() {
        lock.lock()
        stopped = true
        lock.unlock()
    }
}

/// The rules of the Tools tab (see the file's header). Its functions are pure.
public enum Tools {}
