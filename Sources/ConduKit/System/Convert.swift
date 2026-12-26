// Files into other formats, for the Tools tab, with what macOS itself can
// read and write: ImageIO for pictures, AVFoundation for sound and video,
// Core Graphics and PDFKit for PDFs, AppKit's own readers for Word, RTF,
// OpenDocument and plain text. Spreadsheets and presentations are converted
// by LibreOffice (started through `Run.swift`) and only if it is installed.
//
// What holds for every conversion: the original is only read; the new file
// is made in a work folder of Condu's own (`FileGate.workFolder`) and then
// handed over with `FileGate.deliver`, which never writes over anything; and
// Condu itself asks nothing of the internet (LibreOffice, another program,
// may load what a file names, such as a linked picture: not tried;
// `PRIVACY.md`). A job that is stopped or fails leaves
// nothing behind in the user's folder: the work folder goes when the job is
// over, whatever happened.
//
// This file holds the jobs and everything of AVFoundation; it is also the
// only one in Condu where a framework is handed a place to write to itself
// (`AVAssetWriter`, `AVAssetExportSession`, `AVAudioFile`), always a file in
// the work folder (`scripts/check-forbidden.sh`). Pictures and PDF pages are
// in `ConvertPictures.swift`, documents in `ConvertDocuments.swift`,
// LibreOffice in `ConvertOffice.swift`.
//
// Sound and video: a film is made into MP4 by the system's exporter at its
// highest quality (H.264 and AAC); a smaller one (`Tools.smallFilm`) is
// encoded here with the bits a second of `Tools.smallFilmRate`. Sound is
// decoded and written again as AAC (M4A), WAV or FLAC, with at most two
// channels: a film's surround sound is mixed down to stereo. macOS has no
// MP3 encoder, so MP3 is never made. The synchronous ways of asking an
// AVAsset for its tracks are used, on the background queue the job runs on:
// their replacements exist only with async/await (macOS 12 and later),
// which Condu doesn't use.

import AVFoundation
import ConduCore
import Foundation
import PDFKit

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

/// A job couldn't be done; `why` is ready to show (`Tools.Why`).
struct ConvertFailure: Error {
    let why: String
    var needsFolder = false

    init(_ why: String, needsFolder: Bool = false) {
        self.why = why
        self.needsFolder = needsFolder
    }
}

/// The user stopped the job.
struct ConvertStopped: Error {}

public final class MacConverter: Converter {
    private let gate: FileGate
    private let runner: Runner

    public init(gate: FileGate, runner: Runner) {
        self.gate = gate
        self.runner = runner
    }

    public var hasOffice: Bool { runner.has(.soffice) }

    /// What a job made in its work folder: one file, or several with their names (without the ending).
    enum Made {
        case file(URL)
        case files([(file: URL, name: String)])
    }

    /// Whether only LibreOffice can do it.
    static func needsOffice(_ kind: FileKind, _ to: ConvertTo) -> Bool {
        kind.needsOffice || (kind == .pdf && to == .docx)
    }

    public func convert(_ files: [String], kind: FileKind, to: ConvertTo, into folder: URL?, stop: StopFlag,
                        progress: @escaping (Double) -> Void) -> ConvertOutcome {
        var out = ConvertOutcome()
        let tell = Ahead(progress)
        func refuse(_ why: String) -> ConvertOutcome {
            out.failed = files
            out.why = why
            tell(1)
            return out
        }
        guard !files.isEmpty else { return out }
        // It waits: on the main thread the island would stand still.
        guard !Thread.isMainThread else {
            Log.debug("convert: refused on the main thread")
            return refuse(Tools.Why.failed)
        }
        if to == .mp3 { return refuse(Tools.Why.noMP3) }
        if MacConverter.needsOffice(kind, to), !runner.has(.soffice) { return refuse(Tools.Why.needsOffice) }

        // Several pictures become one PDF; everything else is a file at a time.
        let jobs = kind == .picture && to == .pdf ? [files] : files.map { [$0] }
        tell(0)
        for (i, job) in jobs.enumerated() {
            if stop.isSet {
                out.stopped = true
                break
            }
            let part = { (p: Double) in tell((Double(i) + min(max(p, 0), 1)) / Double(jobs.count)) }
            var skipped: [(file: String, why: String)] = []
            do {
                let made = try self.job(job, kind: kind, to: to, into: folder, stop: stop, part: part, skipped: &skipped)
                out.made.append(made)
            } catch is ConvertStopped {
                out.stopped = true
            } catch {
                let failure = error as? ConvertFailure ?? ConvertFailure(Tools.Why.failed)
                // (A job of several pictures that made nothing has already said which of them it couldn't read.)
                skipped += job.filter { file in !skipped.contains { $0.file == file } }.map { ($0, failure.why) }
                out.needsFolder = out.needsFolder || failure.needsFolder
            }
            for (file, why) in skipped {
                if out.failed.isEmpty { out.why = why }
                out.failed.append(file)
            }
            if out.stopped { break }
            part(1)
        }
        tell(1)
        return out
    }

    /// One job: `files` (one, or the pictures of one PDF) made into a result
    /// in the user's folder. The path of what was handed over; files of the
    /// job that were left out go into `skipped`.
    private func job(_ files: [String], kind: FileKind, to: ConvertTo, into folder: URL?, stop: StopFlag,
                     part: @escaping (Double) -> Void, skipped: inout [(file: String, why: String)]) throws -> String {
        let first = URL(fileURLWithPath: files[0])
        let dest = folder ?? first.deletingLastPathComponent()
        let stem = MacConverter.stem(of: first)
        guard !stem.isEmpty else { throw ConvertFailure(Tools.Why.noName) }
        // Known before any work is done: a long film isn't made for nothing.
        guard gate.canDeliver(to: dest), FileManager.default.isWritableFile(atPath: dest.path) else {
            Log.debug("convert: the folder for the result can't be written to")
            throw ConvertFailure(Tools.Why.cantWriteFolder, needsFolder: true)
        }
        let work: URL
        do { work = try gate.workFolder() } catch {
            Log.debug("convert: no work folder: \(type(of: error))")
            throw ConvertFailure(Tools.Why.noRoom)
        }
        defer {
            do { try gate.remove(work) } catch { Log.debug("convert: the work folder stays: \(type(of: error))") }
        }

        let made = try make(files, kind: kind, to: to, work: work, stem: stem, stop: stop, part: part, skipped: &skipped)
        if stop.isSet { throw ConvertStopped() }
        let placed = try place(made, ext: to.ending, in: dest, stem: stem, work: work)
        return placed.path
    }

    /// A file's name without its ending, as a name may be; the whole name if that leaves nothing.
    static func stem(of file: URL) -> String {
        let name = file.lastPathComponent
        let bare = FileGate.cleanName((name as NSString).deletingPathExtension)
        return bare.isEmpty ? FileGate.cleanName(name) : bare
    }

    /// Writes `data` as a file of the work folder.
    private func keep(_ data: Data, _ url: URL) throws {
        do { try gate.write(data, to: url) } catch {
            Log.debug("convert: couldn't write into the work folder: \(type(of: error))")
            throw ConvertFailure(Tools.Why.noRoom)
        }
    }

    // MARK: What each kind is made into

    private func make(_ files: [String], kind: FileKind, to: ConvertTo, work: URL, stem: String, stop: StopFlag,
                      part: @escaping (Double) -> Void, skipped: inout [(file: String, why: String)]) throws -> Made {
        let file = URL(fileURLWithPath: files[0])
        let result = work.appendingPathComponent("result." + to.ending)
        switch (kind, to) {
        case (.picture, .pdf):
            return try picturesPDF(files, into: result, stop: stop, part: part, skipped: &skipped)
        case (.picture, .png), (.picture, .jpg), (.picture, .heic), (.picture, .tiff), (.picture, .bmp):
            return try picture(file, to: to, work: work, stem: stem, stop: stop, part: part)

        case (.pdf, .png), (.pdf, .jpg):
            let (pdf, why) = ConvertPictures.open(CGPDFDocument(file as CFURL))
            guard let doc = pdf else { throw ConvertFailure(why) }
            return try pages(doc, to: to, work: work, stem: stem, stop: stop, part: part)
        case (.pdf, .txt):
            try keep(try pdfText(file), result)
            return .file(result)

        case (.document, .docx), (.document, .rtf), (.document, .txt):
            let text = try document(file)
            guard let data = ConvertDocuments.write(text, as: to) else {
                Log.debug("convert: AppKit couldn't write the document")
                throw ConvertFailure(Tools.Why.failed)
            }
            try keep(data, result)
            return .file(result)
        case (.document, .pdf), (.document, .png), (.document, .jpg):
            let text = try document(file)
            part(0.2)
            if stop.isSet { throw ConvertStopped() }
            guard let data = ConvertDocuments.pdf(text, stop: stop) else {
                if stop.isSet { throw ConvertStopped() }
                throw ConvertFailure(Tools.Why.failed)
            }
            if to == .pdf {
                try keep(data, result)
                return .file(result)
            }
            guard let provider = CGDataProvider(data: data as CFData), let doc = CGPDFDocument(provider) else {
                throw ConvertFailure(Tools.Why.failed)
            }
            return try pages(doc, to: to, work: work, stem: stem, stop: stop, part: { part(0.4 + 0.6 * $0) })

        case (.sound, .m4a), (.sound, .wav), (.sound, .flac), (.video, .m4a), (.video, .wav), (.video, .flac):
            try sound(file, film: kind == .video, to: to, into: result, stop: stop, part: part)
            return .file(result)
        case (.video, .mp4):
            try film(file, into: result, stop: stop, part: part)
            return .file(result)
        case (.video, .mp4Small):
            try smallFilm(file, into: result, stop: stop, part: part)
            return .file(result)

        case (.pdf, .docx), (.sheet, .pdf), (.sheet, .xlsx), (.sheet, .csv), (.slides, .pdf), (.slides, .pptx):
            let made = try ConvertOffice.make(file, kind: kind, to: to, work: work, gate: gate, runner: runner, stop: stop)
            if made.count == 1 { return .file(made[0].file) }
            return .files(made.enumerated().map { i, one in
                (one.file, one.sheet.flatMap { Tools.sheetFileName(stem, $0) } ?? Tools.partName(stem, i + 1, of: made.count))
            })
        case (.slides, .png), (.slides, .jpg):
            let made = try ConvertOffice.make(file, kind: kind, to: .pdf, work: work, gate: gate, runner: runner, stop: stop)
            part(0.5)
            let (pdf, why) = ConvertPictures.open(CGPDFDocument(made[0].file as CFURL))
            guard let doc = pdf else { throw ConvertFailure(why == Tools.Why.locked ? why : Tools.Why.officeFailed) }
            return try pages(doc, to: to, work: work, stem: stem, stop: stop, part: { part(0.5 + 0.5 * $0) })

        default:
            throw ConvertFailure(Tools.Why.notThatFormat)
        }
    }

    // MARK: Pictures and pages

    private func picture(_ file: URL, to: ConvertTo, work: URL, stem: String, stop: StopFlag, part: (Double) -> Void) throws -> Made {
        guard let type = ConvertPictures.type(to), ConvertPictures.canWrite(type) else {
            Log.debug("convert: this Mac can't write \(to)")
            throw ConvertFailure(Tools.Why.notThatFormat)
        }
        return try numbered(ConvertPictures.count(file), to: to, work: work, stem: stem, stop: stop, part: part) { index in
            guard let image = ConvertPictures.read(file, index - 1) else { throw ConvertFailure(Tools.Why.unreadablePicture) }
            guard let data = ConvertPictures.encode(image, as: type) else { throw ConvertFailure(Tools.Why.unwritablePicture) }
            return data
        }
    }

    /// `count` pictures in the work folder, named "report 01"… in their order; one alone is just that picture.
    private func numbered(_ count: Int, to: ConvertTo, work: URL, stem: String, stop: StopFlag, part: (Double) -> Void,
                          _ picture: (_ index: Int) throws -> Data) throws -> Made {
        var made: [(file: URL, name: String)] = []
        for index in 1...max(count, 1) {
            if stop.isSet { throw ConvertStopped() }
            let file = work.appendingPathComponent("pages", isDirectory: true).appendingPathComponent("\(index).\(to.ending)")
            try autoreleasepool { try keep(try picture(index), file) }
            made.append((file, Tools.partName(stem, index, of: count)))
            part(Double(index) / Double(max(count, 1)))
        }
        return made.count == 1 ? .file(made[0].file) : .files(made)
    }

    /// One PDF of the pictures, a page each; one that can't be read is left out and said.
    private func picturesPDF(_ files: [String], into result: URL, stop: StopFlag, part: (Double) -> Void,
                             skipped: inout [(file: String, why: String)]) throws -> Made {
        guard let book = ConvertPictures.PDFPages() else { throw ConvertFailure(Tools.Why.unwritablePicture) }
        var pages = 0
        for (i, file) in files.enumerated() {
            if stop.isSet { throw ConvertStopped() }
            let url = URL(fileURLWithPath: file)
            var whole = true
            for index in 0..<ConvertPictures.count(url) {
                if stop.isSet { throw ConvertStopped() }
                // One picture at a time: read, kept as a JPEG, drawn, and let go before the next is read.
                let done: Bool? = autoreleasepool { ConvertPictures.read(url, index).map { book.add($0) } }
                switch done {
                case nil: whole = false
                case true?: pages += 1
                case false?: throw ConvertFailure(Tools.Why.unwritablePicture)
                }
            }
            if !whole { skipped.append((file, Tools.Why.unreadablePicture)) }
            part(0.8 * Double(i + 1) / Double(files.count))
        }
        guard pages > 0 else { throw ConvertFailure(Tools.Why.unreadablePicture) }
        if stop.isSet { throw ConvertStopped() }
        let data = book.finish()
        try keep(data, result)
        return .file(result)
    }

    /// Every page of `pdf` as a picture in the work folder, named "report 01"… in its order.
    private func pages(_ pdf: CGPDFDocument, to: ConvertTo, work: URL, stem: String, stop: StopFlag,
                       part: (Double) -> Void) throws -> Made {
        guard let type = ConvertPictures.type(to) else { throw ConvertFailure(Tools.Why.notThatFormat) }
        return try numbered(pdf.numberOfPages, to: to, work: work, stem: stem, stop: stop, part: part) { index in
            guard let data = ConvertPictures.page(pdf, index).flatMap({ ConvertPictures.encode($0, as: type) }) else {
                Log.debug("convert: page \(index) couldn't be drawn")
                throw ConvertFailure(Tools.Why.unreadablePDF)
            }
            return data
        }
    }

    /// The text of every page, as UTF-8.
    private func pdfText(_ file: URL) throws -> Data {
        guard let doc = PDFDocument(url: file) else { throw ConvertFailure(Tools.Why.unreadablePDF) }
        // Many locked PDFs are locked only against changes: they open with no password.
        if doc.isLocked, !doc.unlock(withPassword: "") { throw ConvertFailure(Tools.Why.locked) }
        guard doc.pageCount > 0 else { throw ConvertFailure(Tools.Why.unreadablePDF) }
        let all = doc.string ?? ""
        guard !all.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ConvertFailure(Tools.Why.noText) }
        return Data(all.utf8)
    }

    private func document(_ file: URL) throws -> NSAttributedString {
        guard ConvertDocuments.reader(file.pathExtension) != nil else { throw ConvertFailure(Tools.Why.notThatFormat) }
        guard let text = ConvertDocuments.read(file) else {
            Log.debug("convert: AppKit couldn't read the document")
            throw ConvertFailure(Tools.Why.unreadable)
        }
        return text
    }

    // MARK: Handing it over

    /// Hands `made` to the user: one file as "report.png", several as a
    /// folder "report" holding "report 01.png"… Throws a failure that needs
    /// another folder if the gate or the disk says no.
    private func place(_ made: Made, ext: String, in dest: URL, stem: String, work: URL) throws -> URL {
        var thing = made
        var leaf = ext
        if case .files(let list) = made {
            let box = work.appendingPathComponent("result-folder", isDirectory: true)
            do {
                try gate.makeDirectory(box)
                for (file, name) in list {
                    try gate.move(file, to: FileGate.freeName(in: box, base: FileGate.cleanName(name), ext: ext))
                }
            } catch {
                Log.debug("convert: couldn't put the parts together: \(type(of: error))")
                throw ConvertFailure(Tools.Why.noRoom)
            }
            thing = .file(box)
            leaf = ""
        }
        guard case .file(let url) = thing else { throw ConvertFailure(Tools.Why.failed) }
        do {
            return try gate.deliver(url, to: dest, base: stem, ext: leaf)
        } catch {
            Log.debug("convert: the result couldn't be handed over: \(type(of: error))")
            throw ConvertFailure(Tools.Why.cantWriteFolder, needsFolder: true)
        }
    }

    // MARK: Sound and video

    /// A sound or film file, read only from itself: a QuickTime file may name
    /// media elsewhere, even on the internet, and none of that is followed.
    static func asset(_ file: URL) -> AVURLAsset {
        AVURLAsset(url: file, options: [AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue])
    }

    /// What a sound track holds: its rate, channels and, for lossless sound, its bits.
    private static func format(of track: AVAssetTrack) -> (rate: Double, channels: Int, bits: Int) {
        guard let first = track.formatDescriptions.first,
              let d = CMAudioFormatDescriptionGetStreamBasicDescription(first as! CMAudioFormatDescription)?.pointee
        else { return (44_100, 2, 16) }
        var bits = 16
        switch d.mFormatID {
        case kAudioFormatLinearPCM:
            bits = Int(d.mBitsPerChannel)
        case kAudioFormatFLAC, kAudioFormatAppleLossless:
            bits = [1: 16, 2: 20, 3: 24, 4: 32][Int(d.mFormatFlags)] ?? 16
        default:
            break
        }
        let rate = d.mSampleRate > 0 ? d.mSampleRate : 44_100
        return (rate, max(1, Int(d.mChannelsPerFrame)), bits > 16 ? 24 : 16)
    }

    /// A channel layout of one or two channels, as AVFoundation's settings want it.
    private static func layout(_ channels: Int) -> Data {
        var layout = AudioChannelLayout()
        layout.mChannelLayoutTag = channels == 1 ? kAudioChannelLayoutTag_Mono : kAudioChannelLayoutTag_Stereo
        return withUnsafeBytes(of: &layout) { Data($0) }
    }

    /// Sound (or a film's sound) as M4A, WAV or FLAC: decoded with AVAssetReader, written with AVAudioFile.
    private func sound(_ file: URL, film: Bool, to: ConvertTo, into result: URL, stop: StopFlag,
                       part: (Double) -> Void) throws {
        let asset = MacConverter.asset(file)
        guard asset.isReadable else { throw ConvertFailure(Tools.Why.unreadable) }
        guard let track = asset.tracks(withMediaType: .audio).first else {
            throw ConvertFailure(film ? Tools.Why.noSound : Tools.Why.unreadable)
        }
        let own = MacConverter.format(of: track)
        let channels = min(own.channels, 2)
        // AAC is made at the usual rates; the lossless formats keep the sound's own.
        let rate = to == .m4a ? min(own.rate, 48_000) : own.rate
        let reader: AVAssetReader
        do { reader = try AVAssetReader(asset: asset) } catch { throw ConvertFailure(Tools.Why.unreadable) }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
            AVChannelLayoutKey: MacConverter.layout(channels), AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: true,
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw ConvertFailure(Tools.Why.unreadable) }
        reader.add(output)

        var settings: [String: Any] = [AVSampleRateKey: rate, AVNumberOfChannelsKey: channels]
        switch to {
        case .m4a:
            settings[AVFormatIDKey] = kAudioFormatMPEG4AAC
            settings[AVEncoderAudioQualityKey] = AVAudioQuality.high.rawValue
        case .flac:
            settings[AVFormatIDKey] = kAudioFormatFLAC
            settings[AVEncoderBitDepthHintKey] = own.bits
        default:
            settings[AVFormatIDKey] = kAudioFormatLinearPCM
            settings[AVLinearPCMBitDepthKey] = own.bits
            settings[AVLinearPCMIsFloatKey] = false
            settings[AVLinearPCMIsBigEndianKey] = false
            settings[AVLinearPCMIsNonInterleaved] = false
        }
        let seconds = asset.duration.seconds
        // The file is finished when it goes, at the end of this.
        try autoreleasepool {
            let out: AVAudioFile
            do {
                out = try AVAudioFile(forWriting: result, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
            } catch {
                Log.debug("convert: the sound file couldn't be begun: \((error as NSError).code)")
                throw ConvertFailure(Tools.Why.failed)
            }
            guard reader.startReading() else { throw ConvertFailure(Tools.Why.unreadable) }
            defer { if reader.status == .reading { reader.cancelReading() } }
            while let buffer = output.copyNextSampleBuffer() {
                if stop.isSet { throw ConvertStopped() }
                let frames = CMSampleBufferGetNumSamples(buffer)
                guard frames > 0 else { continue }
                guard let pcm = AVAudioPCMBuffer(pcmFormat: out.processingFormat, frameCapacity: AVAudioFrameCount(frames)) else {
                    throw ConvertFailure(Tools.Why.failed)
                }
                pcm.frameLength = AVAudioFrameCount(frames)
                let copied = CMSampleBufferCopyPCMDataIntoAudioBufferList(buffer, at: 0, frameCount: Int32(frames),
                                                                          into: pcm.mutableAudioBufferList)
                guard copied == noErr else {
                    Log.debug("convert: sound couldn't be copied: \(copied)")
                    throw ConvertFailure(Tools.Why.failed)
                }
                do { try out.write(from: pcm) } catch {
                    Log.debug("convert: sound couldn't be written: \((error as NSError).code)")
                    throw ConvertFailure(Tools.Why.failed)
                }
                if seconds > 0 { part(CMSampleBufferGetPresentationTimeStamp(buffer).seconds / seconds) }
            }
        }
        if stop.isSet { throw ConvertStopped() }
        guard reader.status == .completed else {
            Log.debug("convert: the sound was read only in part: \(reader.status.rawValue)")
            throw ConvertFailure(Tools.Why.unreadable)
        }
    }

    /// A film as MP4 (H.264 and AAC), by the system's exporter.
    private func film(_ file: URL, into result: URL, stop: StopFlag, part: (Double) -> Void) throws {
        let asset = MacConverter.asset(file)
        guard asset.isReadable, !asset.tracks(withMediaType: .video).isEmpty else { throw ConvertFailure(Tools.Why.unreadable) }
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality),
              session.supportedFileTypes.contains(.mp4) else {
            Log.debug("convert: the exporter can't make MP4 of this film")
            throw ConvertFailure(Tools.Why.notThatFormat)
        }
        session.outputURL = result
        session.outputFileType = .mp4
        session.shouldOptimizeForNetworkUse = true
        let done = DispatchSemaphore(value: 0)
        session.exportAsynchronously { done.signal() }
        // Begun: a short film may be done before the first look at how far it is.
        part(0.01)
        while done.wait(timeout: .now() + 0.1) == .timedOut {
            if stop.isSet { session.cancelExport() }
            part(Double(session.progress))
        }
        if stop.isSet { throw ConvertStopped() }
        guard session.status == .completed else {
            Log.debug("convert: the exporter failed: \((session.error as NSError?)?.code ?? 0)")
            throw ConvertFailure(Tools.Why.failed)
        }
    }

    /// A smaller film: short side at most 720 (`Tools.smallFilm`), H.264 at
    /// `Tools.smallFilmRate` bits a second, the sound as AAC.
    private func smallFilm(_ file: URL, into result: URL, stop: StopFlag, part: @escaping (Double) -> Void) throws {
        let asset = MacConverter.asset(file)
        guard asset.isReadable, let video = asset.tracks(withMediaType: .video).first else { throw ConvertFailure(Tools.Why.unreadable) }
        let natural = video.naturalSize
        let own = (width: Int(abs(natural.width).rounded()), height: Int(abs(natural.height).rounded()))
        guard own.width > 0, own.height > 0 else { throw ConvertFailure(Tools.Why.unreadable) }
        let size = Tools.smallFilm(width: own.width, height: own.height)
        let rate = Tools.smallFilmRate(Double(video.estimatedDataRate), from: own, to: size)

        let reader: AVAssetReader, writer: AVAssetWriter
        do { reader = try AVAssetReader(asset: asset) } catch { throw ConvertFailure(Tools.Why.unreadable) }
        do { writer = try AVAssetWriter(outputURL: result, fileType: .mp4) } catch { throw ConvertFailure(Tools.Why.failed) }
        writer.shouldOptimizeForNetworkUse = true

        let videoOut = AVAssetReaderTrackOutput(track: video, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        ])
        videoOut.alwaysCopiesSampleData = false
        let videoIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
            AVVideoScalingModeKey: AVVideoScalingModeResizeAspectFill,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: rate, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
        ])
        // Upright or lying as the original is shown.
        videoIn.transform = video.preferredTransform
        videoIn.expectsMediaDataInRealTime = false
        guard reader.canAdd(videoOut), writer.canAdd(videoIn) else { throw ConvertFailure(Tools.Why.failed) }
        reader.add(videoOut)
        writer.add(videoIn)
        var lanes = [(videoOut, videoIn)]

        if let sound = asset.tracks(withMediaType: .audio).first {
            let own = MacConverter.format(of: sound)
            let channels = min(own.channels, 2), soundRate = min(own.rate, 48_000)
            let soundOut = AVAssetReaderTrackOutput(track: sound, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: soundRate, AVNumberOfChannelsKey: channels,
                AVChannelLayoutKey: MacConverter.layout(channels), AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
            ])
            soundOut.alwaysCopiesSampleData = false
            let soundIn = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: soundRate, AVNumberOfChannelsKey: channels,
                AVChannelLayoutKey: MacConverter.layout(channels), AVEncoderBitRateKey: 64_000 * channels,
            ])
            soundIn.expectsMediaDataInRealTime = false
            if reader.canAdd(soundOut), writer.canAdd(soundIn) {
                reader.add(soundOut)
                writer.add(soundIn)
                lanes.append((soundOut, soundIn))
            }
        }

        guard reader.startReading() else { throw ConvertFailure(Tools.Why.unreadable) }
        guard writer.startWriting() else {
            reader.cancelReading()
            Log.debug("convert: the film couldn't be begun: \((writer.error as NSError?)?.code ?? 0)")
            throw ConvertFailure(Tools.Why.failed)
        }
        writer.startSession(atSourceTime: .zero)
        let seconds = asset.duration.seconds
        let group = DispatchGroup()
        for (i, (from, to)) in lanes.enumerated() {
            group.enter()
            var over = false
            // Each lane on a queue of its own; the writer says when it wants more.
            to.requestMediaDataWhenReady(on: DispatchQueue(label: "dev.condu.convert.lane\(i)")) {
                guard !over else { return }
                while to.isReadyForMoreMediaData {
                    guard !stop.isSet, writer.status == .writing, let buffer = from.copyNextSampleBuffer() else {
                        if writer.status == .writing { to.markAsFinished() }
                        over = true
                        group.leave()
                        return
                    }
                    if i == 0, seconds > 0 { part(0.95 * CMSampleBufferGetPresentationTimeStamp(buffer).seconds / seconds) }
                    if !to.append(buffer) {
                        over = true
                        group.leave()
                        return
                    }
                }
            }
        }
        // A writer that failed asks for nothing more: it isn't waited for.
        while group.wait(timeout: .now() + 0.1) == .timedOut {
            if writer.status == .failed { break }
        }
        if stop.isSet || writer.status != .writing || reader.status == .failed {
            if reader.status == .reading { reader.cancelReading() }
            if stop.isSet {
                if writer.status == .writing { writer.cancelWriting() }
                throw ConvertStopped()
            }
            Log.debug("convert: the film stopped half way: \(reader.status.rawValue) \(writer.status.rawValue)")
            if writer.status == .writing { writer.cancelWriting() }
            throw ConvertFailure(Tools.Why.failed)
        }
        let finished = DispatchSemaphore(value: 0)
        writer.finishWriting { finished.signal() }
        finished.wait()
        guard writer.status == .completed else {
            Log.debug("convert: the film couldn't be finished: \((writer.error as NSError?)?.code ?? 0)")
            throw ConvertFailure(Tools.Why.failed)
        }
    }
}

/// Tells how far a job is, never going back, from any thread.
private final class Ahead {
    private let lock = NSLock()
    private var last = -1.0
    private let tell: (Double) -> Void

    init(_ tell: @escaping (Double) -> Void) {
        self.tell = tell
    }

    func callAsFunction(_ p: Double) {
        let p = p.isFinite ? min(max(p, 0), 1) : 0
        lock.lock()
        let ahead = p > last
        if ahead { last = p }
        lock.unlock()
        if ahead { tell(p) }
    }
}

/// A converter that converts nothing, for the tab's drawing tests: it notes
/// what was asked and answers as it was told, without touching the disk.
public final class ScriptedConverter: Converter {
    public var office = false
    public private(set) var asked: [(files: [String], kind: FileKind, to: ConvertTo, folder: URL?)] = []
    /// What a job "gives"; without one, every file is made beside its original (only as a path).
    public var outcome: (([String], FileKind, ConvertTo, URL?) -> ConvertOutcome)?
    /// How far it says it got, in order, before it answers.
    public var parts: [Double] = []
    private let lock = NSLock()

    public init() {}

    public var hasOffice: Bool { office }

    public func convert(_ files: [String], kind: FileKind, to: ConvertTo, into folder: URL?, stop: StopFlag,
                        progress: @escaping (Double) -> Void) -> ConvertOutcome {
        lock.lock()
        asked.append((files, kind, to, folder))
        let outcome = self.outcome, parts = self.parts
        lock.unlock()
        parts.forEach(progress)
        if let outcome = outcome { return outcome(files, kind, to, folder) }
        let jobs = kind == .picture && to == .pdf && !files.isEmpty ? [files[0]] : files
        return ConvertOutcome(made: jobs.map { file in
            let url = URL(fileURLWithPath: file)
            let place = folder ?? url.deletingLastPathComponent()
            return place.appendingPathComponent(MacConverter.stem(of: url)).appendingPathExtension(to.ending).path
        })
    }
}

public extension Services {
    func converter(_ gate: FileGate) -> Converter {
        self.get("converter") { MacConverter(gate: gate, runner: self.runner) as Converter }
    }
}
