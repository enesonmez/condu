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

// MARK: - Kinds of file

public extension Tools {
    /// Endings (lowercase, no dot) macOS can read, by kind.
    static let pictures = ["png", "jpg", "jpeg", "heic", "heif", "tif", "tiff", "bmp", "gif", "webp"]
    static let sounds = ["mp3", "m4a", "wav", "flac", "aac", "aiff", "aif", "caf"]
    static let videos = ["mp4", "mov", "m4v", "3gp"]
    static let documents = ["docx", "doc", "rtf", "odt", "txt"]
    static let sheets = ["xlsx", "xls", "xlsm", "ods", "csv"]
    static let slides = ["pptx", "ppt", "pptm", "ppsx", "pps", "odp"]

    /// Every ending that can be converted.
    static var endings: [String] {
        pictures + sounds + videos + documents + ["pdf"] + sheets + slides
    }

    /// "Holiday.JPG" gives "jpg"; "" when there is none (a name like ".png" is a hidden file, not an ending).
    static func ending(_ path: String) -> String {
        (path as NSString).pathExtension.lowercased()
    }

    static func kind(of path: String) -> FileKind? {
        let e = ending(path)
        let kinds: [([String], FileKind)] = [
            (pictures, .picture), (sounds, .sound), (videos, .video), (documents, .document),
            (["pdf"], .pdf), (sheets, .sheet), (slides, .slides),
        ]
        return kinds.first { $0.0.contains(e) }?.1
    }

    /// The files of the first convertible one's kind, in their order: what is converted together.
    /// Nil when none can be converted.
    static func together(_ files: [String]) -> (kind: FileKind, files: [String])? {
        guard let first = files.lazy.compactMap({ kind(of: $0) }).first else { return nil }
        return (first, files.filter { kind(of: $0) == first })
    }

    // MARK: What can be made

    /// What to offer for `files`, in the order shown; never the format all of them already have.
    /// `office` says whether LibreOffice is there (sheets and slides need it, and so does a PDF into Word).
    static func offers(_ kind: FileKind, _ files: [String], office: Bool) -> [ConvertTo] {
        let all: [ConvertTo]
        switch kind {
        case .picture: all = [.png, .jpg, .heic, .pdf, .tiff, .bmp]
        case .sound: all = [.m4a, .wav, .flac, .mp3]
        case .video: all = [.mp4, .mp4Small, .m4a, .wav, .mp3]
        case .document: all = [.pdf, .docx, .txt, .rtf, .jpg, .png]
        case .pdf: all = office ? [.docx, .txt, .jpg, .png] : [.txt, .jpg, .png]
        case .sheet: all = office ? [.pdf, .xlsx, .csv] : []
        case .slides: all = office ? [.pdf, .pptx, .jpg, .png] : []
        }
        return all.filter { to in !files.allSatisfy { already(to, $0) } }
    }

    /// The file has this format already ("jpeg" is a jpg, "tif" a tiff, "heif" a heic).
    /// A smaller film of an mp4 makes sense, so `.mp4Small` is never "already".
    private static func already(_ to: ConvertTo, _ file: String) -> Bool {
        if to == .mp4Small { return false }
        switch ending(file) {
        case "jpeg": return to == .jpg
        case "tif": return to == .tiff
        case "heif": return to == .heic
        case let e: return e == to.ending
        }
    }

    /// Shown dimmed and can't be pressed: macOS has no encoder for it.
    static let unavailable: Set<ConvertTo> = [.mp3]

    static func label(_ to: ConvertTo) -> String {
        switch to {
        case .png: return "PNG"
        case .jpg: return "JPG"
        case .heic: return "HEIC"
        case .tiff: return "TIFF"
        case .bmp: return "BMP"
        case .pdf: return "PDF"
        case .mp4: return "MP4"
        case .mp4Small: return "MP4 720p"
        case .m4a: return "M4A"
        case .wav: return "WAV"
        case .flac: return "FLAC"
        case .mp3: return "MP3"
        case .docx: return "Word"
        case .rtf: return "RTF"
        case .txt: return tr("Text")
        case .xlsx: return "Excel"
        case .csv: return "CSV"
        case .pptx: return "PowerPoint"
        }
    }

    // MARK: What the tab says

    private static func name(_ path: String) -> String {
        (path as NSString).lastPathComponent
    }

    /// "holiday.png", or "4 pictures".
    static func called(_ kind: FileKind, _ files: [String]) -> String {
        if files.count == 1 { return name(files[0]) }
        let n = files.count
        switch kind {
        case .picture: return trf("{} pictures", n)
        case .sound: return trf("{} sound files", n)
        case .video: return trf("{} videos", n)
        case .document: return trf("{} documents", n)
        case .pdf: return trf("{} PDFs", n)
        case .sheet: return trf("{} spreadsheets", n)
        case .slides: return trf("{} presentations", n)
        }
    }

    /// "Saved as holiday.jpg", or "4 files saved".
    static func madeText(_ made: [String]) -> String {
        made.count == 1 ? trf("Saved as {}", name(made[0])) : trf("{} files saved", made.count)
    }

    /// The line under it: which weren't converted, if any.
    static func restText(_ outcome: ConvertOutcome) -> String {
        let failed = outcome.failed
        if failed.isEmpty {
            return outcome.stopped ? tr("Stopped; the rest wasn't converted") : tr("Next to the original, which is unchanged")
        }
        if failed.count == 1 { return trf("Not converted: {}", name(failed[0])) }
        return trf("Not converted: {} and {} more", name(failed[0]), failed.count - 1)
    }

    // MARK: Screenshots

    /// "Screenshot 2026-12-07 at 03.45.12" (macOS' own way of naming them), in `calendar`'s time zone.
    static func shotName(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func two(_ n: Int?) -> String { String(format: "%02d", n ?? 0) }
        return "Screenshot \(String(format: "%04d", c.year ?? 0))-\(two(c.month))-\(two(c.day)) at \(two(c.hour)).\(two(c.minute)).\(two(c.second))"
    }

    /// The newest pictures first (PNG only, by ending, any case), at most `most`.
    static func newest(_ files: [(path: String, changed: Date)], most: Int) -> [String] {
        let pngs = files.filter { ending($0.path) == "png" }
        // A stable order for pictures changed at the same moment.
        let sorted = pngs.enumerated().sorted {
            $0.element.changed != $1.element.changed ? $0.element.changed > $1.element.changed : $0.offset < $1.offset
        }
        return sorted.prefix(max(most, 0)).map { $0.element.path }
    }

    /// Where screenshots are kept. `setting` is `[screenshots] folder`: "" means the usual place, which is
    /// `home/Pictures/Screenshots` when Condu runs with its usual data folder (`usualData`) and
    /// `dataDir/screenshots` otherwise (a test's Condu never writes into the user's Pictures).
    /// "~/x" is `home/x`; a full path is itself. Anything else (a path that starts nowhere) is the usual place.
    static func shotFolder(_ setting: String, home: URL, dataDir: URL, usualData: Bool) -> URL {
        let s = setting.trimmingCharacters(in: .whitespaces)
        if s == "~" { return home }
        if s.hasPrefix("~/") {
            return home.appendingPathComponent(String(s.dropFirst(2)), isDirectory: true)
        }
        if s.hasPrefix("/") { return URL(fileURLWithPath: s, isDirectory: true) }
        if usualData {
            return home.appendingPathComponent("Pictures", isDirectory: true).appendingPathComponent("Screenshots", isDirectory: true)
        }
        return dataDir.appendingPathComponent("screenshots", isDirectory: true)
    }

    /// A picture of `w` × `h` whole and in the middle of `r` (never blown up beyond `r`, shape kept).
    static func fitted(w: Double, h: Double, in r: Rect) -> Rect {
        let pw = max(w, 1), ph = max(h, 1)
        let k = max(0, min(r.w / pw, r.h / ph, 1))
        return Rect(x: r.x + (r.w - pw * k) / 2, y: r.y + (r.h - ph * k) / 2, w: pw * k, h: ph * k)
    }
}

// MARK: - The converter's state

/// Where the converter is: what is ready, what runs, what was made. Pure; the work itself is elsewhere.
public struct ConvertWork: Equatable {
    public enum State: Equatable {
        case empty
        case ready(kind: FileKind, files: [String])
        case running(job: Int, to: ConvertTo, part: Double, kind: FileKind, files: [String])
        /// At least one file was made.
        case done(ConvertOutcome)
    }

    public private(set) var state: State = .empty
    /// Why the last try didn't work, ready to show; nil when there is nothing to say.
    public private(set) var trouble: String?
    /// The last try couldn't put its result beside the original: the tab offers to pick another folder.
    public private(set) var needsFolder = false
    private var jobs = 0

    public init() {}

    public var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    /// Takes new files in, unless a job runs.
    public mutating func take(_ files: [String]) {
        if isRunning {
            trouble = tr("Wait for this one first")
            return
        }
        guard let (kind, same) = Tools.together(files) else {
            trouble = tr("That kind of file can't be converted")
            return
        }
        state = .ready(kind: kind, files: same)
        trouble = nil
        needsFolder = false
    }

    /// Starts converting what is ready; gives the new job's number (1, 2, 3…), or nil when nothing is ready
    /// or `to` can't be made on this Mac.
    public mutating func start(_ to: ConvertTo) -> Int? {
        guard case .ready(let kind, let files) = state, !Tools.unavailable.contains(to) else { return nil }
        jobs += 1
        trouble = nil
        needsFolder = false
        state = .running(job: jobs, to: to, part: 0, kind: kind, files: files)
        return jobs
    }

    /// True when it was this job's and the part changed (clamped to 0...1).
    public mutating func progress(job: Int, _ part: Double) -> Bool {
        guard case .running(let j, let to, let old, let kind, let files) = state, j == job else { return false }
        let now = min(max(part.isNaN ? 0 : part, 0), 1)
        if now == old { return false }
        state = .running(job: j, to: to, part: now, kind: kind, files: files)
        return true
    }

    public enum Ended: Equatable { case converted, partly, failed, stopped }

    /// The job ended. Nil when it wasn't the running job (an old one: nothing changes).
    public mutating func finished(job: Int, _ outcome: ConvertOutcome) -> Ended? {
        guard case .running(let j, _, _, let kind, let files) = state, j == job else { return nil }
        trouble = nil
        if !outcome.made.isEmpty {
            state = .done(outcome)
            return outcome.failed.isEmpty ? .converted : .partly
        }
        // Another format may still work.
        state = .ready(kind: kind, files: files)
        if outcome.stopped { return .stopped }
        trouble = outcome.why.isEmpty ? nil : outcome.why
        needsFolder = outcome.needsFolder
        return .failed
    }

    /// Puts the files away. Does nothing while a job runs.
    public mutating func clear() {
        if isRunning { return }
        state = .empty
        trouble = nil
        needsFolder = false
    }

    /// The tab closed: forgets the trouble, keeps the rest.
    public mutating func forgetTrouble() {
        trouble = nil
    }
}
