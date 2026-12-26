// The file converter (`System/Convert*.swift`) converting real files: every
// one of them made up by the test in a folder of its own under the
// temporary folder (pictures drawn with Core Graphics, PDFs with Core Text,
// documents with AppKit, a tone, a second of film). No file of this Mac is
// read and nothing outside that folder is written. LibreOffice is played
// by the test (`ScriptedRunner`): the real one is never started.
//
// After every conversion the bench checks what must always hold: the
// originals are byte for byte as they were, with the same modification
// date; no work folder is left; and the progress only went forward, to 1.

import AppKit
import AVFoundation
import PDFKit
import Testing
@testable import ConduCore
@testable import ConduKit

/// A converter over folders of its own: the gate's places, and "the user's folder" beside them.
final class ConvertBench {
    let root: URL
    let gate: FileGate
    let user: URL
    let runner = ScriptedRunner()
    let converter: MacConverter
    /// The originals as they were put: their bytes and modification dates.
    private var originals: [String: (Data, Date)] = [:]
    private let fm = FileManager.default

    init() {
        root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-convert-\(UUID().uuidString.prefix(8))")
            .resolvingSymlinksInPath()
        gate = FileGate(dataDir: root.appendingPathComponent("data"), tempDir: root.appendingPathComponent("tmp"),
                        home: root.appendingPathComponent("home"))
        user = root.appendingPathComponent("user", isDirectory: true)
        for folder in [gate.dataDir, gate.tempDir, user] { try? fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        // No LibreOffice unless a test says so.
        runner.tools = []
        converter = MacConverter(gate: gate, runner: runner)
    }

    deinit {
        // A folder a test made read-only is given back first, so it can go.
        if let all = fm.enumerator(atPath: root.path) {
            for case let name as String in all {
                try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.appendingPathComponent(name).path)
            }
        }
        try? fm.removeItem(at: root)
    }

    /// Puts an original into the user's folder (or `folder`) and remembers it.
    @discardableResult
    func put(_ data: Data, _ name: String, in folder: URL? = nil) -> String {
        let url = (folder ?? user).appendingPathComponent(name)
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url)
        // An hour ago, so that a change would show.
        let then = Date(timeIntervalSinceNow: -3600)
        try? fm.setAttributes([.modificationDate: then], ofItemAtPath: url.path)
        originals[url.path] = (data, modified(url.path))
        return url.path
    }

    func modified(_ path: String) -> Date {
        (try? fm.attributesOfItem(atPath: path)[.modificationDate] as? Date) ?? .distantPast
    }

    /// Converts, then checks what must always hold (see the file's header).
    func convert(_ files: [String], _ kind: FileKind, _ to: ConvertTo, into folder: URL? = nil, stop: StopFlag = StopFlag(),
                 progress: ((Double) -> Void)? = nil, sourceLocation: SourceLocation = #_sourceLocation) -> ConvertOutcome {
        let lock = NSLock()
        var told: [Double] = []
        let out = converter.convert(files, kind: kind, to: to, into: folder, stop: stop) { p in
            lock.lock()
            told.append(p)
            lock.unlock()
            progress?(p)
        }
        for (path, (data, date)) in originals {
            #expect(fm.contents(atPath: path) == data, "an original changed", sourceLocation: sourceLocation)
            #expect(modified(path) == date, "an original's date changed", sourceLocation: sourceLocation)
        }
        #expect(workFolders.isEmpty, "a work folder was left", sourceLocation: sourceLocation)
        lock.lock()
        let seen = told
        lock.unlock()
        #expect(seen == seen.sorted() && seen.last == 1 && seen.allSatisfy { $0 >= 0 && $0 <= 1 },
                "progress went back or didn't end", sourceLocation: sourceLocation)
        return out
    }

    /// What a folder holds, by name (hidden files left out).
    func names(_ folder: URL? = nil) -> [String] {
        ((try? fm.contentsOfDirectory(atPath: (folder ?? user).path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    }

    var workFolders: [String] {
        ((try? fm.contentsOfDirectory(atPath: gate.tempDir.path)) ?? []).filter { $0.hasPrefix("work-") }
    }

    func url(_ name: String) -> URL { user.appendingPathComponent(name) }
}

// MARK: Made-up files

enum Sample {
    static let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

    /// A colour of sRGB (`CGColor(red:…)` is of another space, and comes out a little different).
    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
        CGColor(colorSpace: sRGB, components: [r, g, b, 1])!
    }

    /// A picture whose left half is red and right half blue; with `clear`, the left half is see-through.
    static func picture(_ w: Int, _ h: Int, clear: Bool = false) -> CGImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        if !clear {
            ctx.setFillColor(Sample.rgb(1, 0, 0))
            ctx.fill(CGRect(x: 0, y: 0, width: w / 2, height: h))
        }
        ctx.setFillColor(Sample.rgb(0, 0, 1))
        ctx.fill(CGRect(x: w / 2, y: 0, width: w - w / 2, height: h))
        return ctx.makeImage()!
    }

    static func file(_ image: CGImage, _ type: String, orientation: Int? = nil) -> Data {
        let data = NSMutableData()
        let dest = CGImageDestinationCreateWithData(data, type as CFString, 1, nil)!
        var props: [CFString: Any] = [:]
        if let o = orientation { props[kCGImagePropertyOrientation] = o }
        CGImageDestinationAddImage(dest, image, props as CFDictionary)
        CGImageDestinationFinalize(dest)
        return data as Data
    }

    /// A scan: a TIFF with a page of each width, 40 high.
    static func scan(_ widths: [Int]) -> Data {
        let data = NSMutableData()
        let dest = CGImageDestinationCreateWithData(data, "public.tiff" as CFString, widths.count, nil)!
        for w in widths { CGImageDestinationAddImage(dest, picture(w, 40), nil) }
        CGImageDestinationFinalize(dest)
        return data as Data
    }

    static func png(_ w: Int, _ h: Int, clear: Bool = false) -> Data { file(picture(w, h, clear: clear), "public.png") }

    /// A PDF of `pages` pages of `size` points, each with its words drawn by Core Text; `password` locks it.
    static func pdf(_ pages: [String], size: CGSize = CGSize(width: 200, height: 100), password: String? = nil) -> Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: size)
        var info: [CFString: Any] = [:]
        if let p = password {
            info[kCGPDFContextUserPassword] = p
            info[kCGPDFContextOwnerPassword] = p
        }
        let ctx = CGContext(consumer: CGDataConsumer(data: data as CFMutableData)!, mediaBox: &box, info as CFDictionary)!
        for words in pages {
            ctx.beginPDFPage(nil)
            ctx.setFillColor(Sample.rgb(0, 0.5, 0))
            ctx.fill(CGRect(x: 0, y: 0, width: size.width / 4, height: size.height))
            if !words.isEmpty {
                let font = CTFontCreateWithName("Helvetica" as CFString, 14, nil)
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: words, attributes: [.font: font]))
                ctx.textPosition = CGPoint(x: size.width / 3, y: size.height / 2)
                CTLineDraw(line, ctx)
            }
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return data as Data
    }

    static func document(_ text: String, _ type: NSAttributedString.DocumentType) -> Data {
        let s = NSAttributedString(string: text, attributes: [.font: NSFont(name: "Helvetica", size: 12)!])
        return try! s.data(from: NSRange(location: 0, length: s.length), documentAttributes: [.documentType: type])
    }

    /// Half a second of a tone, as a WAV file.
    static func tone(_ url: URL, seconds: Double = 0.5) throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        let frames = AVAudioFrameCount(44_100 * seconds)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        for i in 0..<Int(frames) { buffer.floatChannelData![0][i] = Float(sin(Double(i) * 0.06) * 0.3) }
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
        ])
        try file.write(from: buffer)
    }

    /// A second of film, `w` × `h`, ten frames a second, with a tone if `sound`.
    static func film(_ url: URL, _ w: Int, _ h: Int, sound: Bool, turned: Bool = false) throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
        ])
        video.expectsMediaDataInRealTime = false
        // Filmed with the phone upright: stored lying, shown turned a quarter.
        if turned { video.transform = CGAffineTransform(rotationAngle: .pi / 2) }
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w,
            kCVPixelBufferHeightKey as String: h,
        ])
        writer.add(video)
        var audio: AVAssetWriterInput?
        if sound {
            let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000,
            ])
            a.expectsMediaDataInRealTime = false
            writer.add(a)
            audio = a
        }
        #expect(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        let fps = 10, rate = 44_100
        func wait(_ input: AVAssetWriterInput) {
            let until = Date(timeIntervalSinceNow: 5)
            while !input.isReadyForMoreMediaData, Date() < until { usleep(1000) }
        }
        for i in 0..<fps {
            wait(video)
            var pixels: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pixels)
            let buffer = pixels!
            CVPixelBufferLockBaseAddress(buffer, [])
            memset(CVPixelBufferGetBaseAddress(buffer), Int32(20 * i), CVPixelBufferGetDataSize(buffer))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: CMTimeScale(fps)))
            if let a = audio {
                wait(a)
                a.append(toneBuffer(from: i * rate / fps, count: rate / fps, rate: rate))
            }
        }
        video.markAsFinished()
        audio?.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        #expect(writer.status == .completed)
    }

    /// `count` frames of a tone from frame `from`, as 16-bit samples for a writer.
    static func toneBuffer(from: Int, count: Int, rate: Int) -> CMSampleBuffer {
        var samples = (0..<count).map { Int16(sin(Double(from + $0) * 0.06) * 8000) }
        var asbd = AudioStreamBasicDescription(mSampleRate: Float64(rate), mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
                                               mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1,
                                               mBitsPerChannel: 16, mReserved: 0)
        var format: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil,
                                       extensions: nil, formatDescriptionOut: &format)
        var block: CMBlockBuffer?
        let bytes = count * 2
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil,
                                           customBlockSource: nil, offsetToData: 0, dataLength: bytes,
                                           flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block)
        samples.withUnsafeMutableBytes { raw in
            _ = CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block!, offsetIntoDestination: 0, dataLength: bytes)
        }
        var out: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block!, formatDescription: format!,
                                                             sampleCount: count,
                                                             presentationTimeStamp: CMTime(value: CMTimeValue(from), timescale: CMTimeScale(rate)),
                                                             packetDescriptions: nil, sampleBufferOut: &out)
        return out!
    }
}

// MARK: Looking at results

/// A picture file's size in pixels, as it is stored; nil if ImageIO can't read it.
private func stored(_ url: URL) -> (w: Int, h: Int)? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let w = info[kCGImagePropertyPixelWidth] as? Int, let h = info[kCGImagePropertyPixelHeight] as? Int else { return nil }
    return (w, h)
}

/// The colour at (x, y) from the top left of a picture file, as red, green and blue from 0 to 255.
private func colour(_ url: URL, _ x: Int, _ y: Int) -> [Int] {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        return []
    }
    var px = [UInt8](repeating: 0, count: 4)
    let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: Sample.sRGB,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
    return [Int(px[0]), Int(px[1]), Int(px[2])]
}

private func near(_ a: [Int], _ b: [Int], _ by: Int = 40) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= by }
}

private func seconds(_ url: URL) -> Double { AVURLAsset(url: url).duration.seconds }

private func filmSize(_ url: URL) -> CGSize? {
    guard let track = AVURLAsset(url: url).tracks(withMediaType: .video).first else { return nil }
    let shown = track.naturalSize.applying(track.preferredTransform)
    return CGSize(width: abs(shown.width), height: abs(shown.height))
}

private let red = [255, 0, 0], blue = [0, 0, 255], white = [255, 255, 255]

// MARK: Pictures

@Suite struct ConvertingPictures {
    @Test func everyPictureFormatComesOutAtItsSizeAndTheRightWayRound() throws {
        let bench = ConvertBench()
        let a = bench.put(Sample.png(40, 30), "a.png")
        for to in [ConvertTo.jpg, .heic, .tiff, .bmp, .png] {
            let out = bench.convert([a], .picture, to)
            #expect(out.failed.isEmpty && out.why.isEmpty && !out.stopped, "\(to)")
            let expected = to == .png ? "a 2.png" : "a.\(to.ending)"
            #expect(out.made == [bench.url(expected).path], "\(to)")
            let made = bench.url(expected)
            #expect(stored(made)! == (40, 30), "\(to)")
            #expect(near(colour(made, 2, 2), red) && near(colour(made, 37, 27), blue), "\(to)")
        }
        #expect(bench.names() == ["a 2.png", "a.bmp", "a.heic", "a.jpg", "a.png", "a.tiff"])
    }

    @Test func aPictureTurnedByItsCameraComesOutUpright() throws {
        let bench = ConvertBench()
        // Stored lying (red on the left), to be shown turned a quarter clockwise: red at the top.
        let turned = bench.put(Sample.file(Sample.picture(40, 20), "public.jpeg", orientation: 6), "camera.jpg")
        let out = bench.convert([turned], .picture, .png)
        let made = bench.url("camera.png")
        #expect(out.made == [made.path])
        #expect(stored(made)! == (20, 40))
        #expect(near(colour(made, 10, 3), red) && near(colour(made, 10, 36), blue))
    }

    @Test func aPictureThatMovesGivesItsFirstFrame() throws {
        let bench = ConvertBench()
        let data = NSMutableData()
        let gif = try #require(CGImageDestinationCreateWithData(data, "com.compuserve.gif" as CFString, 2, nil))
        CGImageDestinationAddImage(gif, Sample.picture(40, 30), nil)
        CGImageDestinationAddImage(gif, Sample.picture(40, 30, clear: true), nil)
        #expect(CGImageDestinationFinalize(gif))
        let moving = bench.put(data as Data, "moving.gif")
        #expect(bench.convert([moving], .picture, .png).made == [bench.url("moving.png").path])
        #expect(stored(bench.url("moving.png"))! == (40, 30))
        #expect(near(colour(bench.url("moving.png"), 2, 2), red))
    }

    @Test func aSeeThroughPictureBecomesWhiteInAJPEG() {
        let bench = ConvertBench()
        let clear = bench.put(Sample.png(40, 30, clear: true), "clear.png")
        #expect(bench.convert([clear], .picture, .jpg).made.count == 1)
        #expect(near(colour(bench.url("clear.jpg"), 3, 15), white, 8))
        #expect(near(colour(bench.url("clear.jpg"), 36, 15), blue))
        // In a PNG it stays see-through.
        #expect(bench.convert([clear], .picture, .png).made.count == 1)
    }

    @Test func severalPicturesBecomeOnePDFAPageEachInTheirShape() throws {
        let bench = ConvertBench()
        let wide = bench.put(Sample.png(400, 200), "wide.png")
        let tall = bench.put(Sample.file(Sample.picture(100, 200), "public.jpeg"), "tall.jpg")
        let bad = bench.put(Data("not a picture".utf8), "bad.png")
        var parts: [Double] = []
        let out = bench.convert([wide, bad, tall], .picture, .pdf, progress: { parts.append($0) })
        #expect(out.made == [bench.url("wide.pdf").path])
        // The one that couldn't be read is said, and left out.
        #expect(out.failed == [bad] && out.why == Tools.Why.unreadablePicture)
        let pdf = try #require(PDFDocument(url: bench.url("wide.pdf")))
        #expect(pdf.pageCount == 2)
        #expect(pdf.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 842, height: 421))
        #expect(pdf.page(at: 1)?.bounds(for: .mediaBox).size == CGSize(width: 421, height: 842))
        // The pictures are kept as JPEGs, not as raw pixels.
        let bytes = try Data(contentsOf: bench.url("wide.pdf"))
        #expect(bytes.range(of: Data("/DCTDecode".utf8)) != nil)
        #expect(bytes.count < 400 * 200 * 3)
        #expect(parts.count > 2)
        #expect(bench.names() == ["bad.png", "tall.jpg", "wide.pdf", "wide.png"])
    }

    @Test func aScanOfSeveralPagesLosesNoneOfThem() throws {
        let bench = ConvertBench()
        let scan = bench.put(Sample.scan([60, 80, 100]), "scan.tiff"), photo = bench.put(Sample.png(20, 40), "photo.png")
        let out = bench.convert([scan, photo], .picture, .pdf)
        #expect(out.made == [bench.url("scan.pdf").path] && out.failed.isEmpty)
        let pdf = try #require(PDFDocument(url: bench.url("scan.pdf")))
        let shapes = (0..<pdf.pageCount).compactMap { pdf.page(at: $0)?.bounds(for: .mediaBox).size }.map { ($0.width / $0.height * 40).rounded() }
        #expect(shapes == [60, 80, 100, 20], "every page of the scan in its order, then the photo")
        // As pictures: a folder, as a PDF of several pages gives; one page alone is one picture.
        #expect(bench.convert([scan], .picture, .png).made == [bench.url("scan").path])
        #expect(bench.names(bench.url("scan")) == ["scan 01.png", "scan 02.png", "scan 03.png"])
        #expect(stored(bench.url("scan/scan 03.png"))! == (100, 40))
        // Two pages of one size are two pages; one picture in two sizes, as AppKit writes it for both kinds of screen, is one.
        #expect(ConvertPictures.count(URL(fileURLWithPath: bench.put(Sample.scan([60, 60]), "two.tiff"))) == 2)
        let logo = NSImage(size: NSSize(width: 30, height: 20))
        for scale in [1, 2] {
            let rep = NSBitmapImageRep(cgImage: Sample.picture(30 * scale, 20 * scale))
            rep.size = logo.size
            logo.addRepresentation(rep)
        }
        let both = bench.put(try #require(logo.tiffRepresentation), "logo.tiff")
        #expect(CGImageSourceGetCount(try #require(CGImageSourceCreateWithURL(URL(fileURLWithPath: both) as CFURL, nil))) == 2)
        #expect(bench.convert([both], .picture, .png).made == [bench.url("logo.png").path])
        let single = bench.put(Sample.scan([60]), "single.tif")
        #expect(bench.convert([single], .picture, .jpg).made == [bench.url("single.jpg").path])
    }

    @Test func picturesThatCantBeReadMakeNoPDF() {
        let bench = ConvertBench()
        let one = bench.put(Data("not a picture".utf8), "one.png")
        let two = bench.put(Data((0..<64).map { UInt8($0) }), "two.png")
        let out = bench.convert([one, two], .picture, .pdf)
        #expect(out.made.isEmpty && Set(out.failed) == [one, two] && out.why == Tools.Why.unreadablePicture)
        #expect(bench.names() == ["one.png", "two.png"])
    }

    @Test func aSmallFileThatUnpacksToGigabytesIsRefusedBeforeItIsOpened() throws {
        /// One colour, a bit for each pixel: 25 MB in memory, about 110 KB as a file.
        func black(_ w: Int, _ h: Int) throws -> Data {
            let row = (w + 7) / 8, all = try #require(CGDataProvider(data: Data(count: row * h) as CFData))
            return Sample.file(try #require(CGImage(width: w, height: h, bitsPerComponent: 1, bitsPerPixel: 1, bytesPerRow: row,
                                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: all, decode: nil,
                                                    shouldInterpolate: false, intent: .defaultIntent)), "public.png")
        }
        let bench = ConvertBench()
        let huge = bench.put(try black(20_000, 10_001), "huge.png")
        for to in [ConvertTo.jpg, .pdf] {
            let out = bench.convert([huge], .picture, to)
            #expect(out.made.isEmpty && out.failed == [huge] && out.why == Tools.Why.unreadablePicture)
        }
        // The largest cameras and panoramas are read (200 megapixels: 16,320 × 12,240).
        #expect(ConvertPictures.read(URL(fileURLWithPath: bench.put(try black(16_320, 12_240), "camera.png")))?.width == 16_320)
    }

    @Test func nothingIsEverOverwritten() throws {
        let bench = ConvertBench()
        let a = bench.put(Sample.png(20, 20), "a.png")
        #expect(bench.convert([a], .picture, .jpg).made == [bench.url("a.jpg").path])
        #expect(bench.convert([a], .picture, .jpg).made == [bench.url("a 2.jpg").path])
        // A file that already has the name keeps its bytes.
        let b = bench.put(Sample.png(20, 20), "b.png")
        let mine = bench.put(Data("mine".utf8), "b.jpg")
        #expect(bench.convert([b], .picture, .jpg).made == [bench.url("b 2.jpg").path])
        #expect(FileManager.default.contents(atPath: mine) == Data("mine".utf8))
    }

    @Test func aFileThatCantBeReadIsSaidAndTheNextIsStillConverted() {
        let bench = ConvertBench()
        let bad = bench.put(Data((0..<64).map { UInt8($0) }), "bad.png")
        let good = bench.put(Sample.png(20, 20), "good.png")
        let out = bench.convert([bad, good], .picture, .jpg)
        #expect(out.failed == [bad] && out.why == Tools.Why.unreadablePicture)
        #expect(out.made == [bench.url("good.jpg").path])
        #expect(!out.needsFolder && !out.stopped)
        #expect(bench.names() == ["bad.png", "good.jpg", "good.png"])
    }
}

// MARK: PDFs and documents

@Suite struct ConvertingPDFsAndDocuments {
    @Test func aPDFsPagesBecomeAFolderOfPicturesInOrder() throws {
        let bench = ConvertBench()
        let x = bench.put(Sample.pdf(["one", "two", "three"]), "x.pdf")
        let out = bench.convert([x], .pdf, .png)
        let folder = bench.url("x")
        #expect(out.made == [folder.path] && out.failed.isEmpty)
        #expect(bench.names(folder) == ["x 01.png", "x 02.png", "x 03.png"])
        // 200 × 100 points at 200 dots per inch, on white, the green strip on the left.
        let page = folder.appendingPathComponent("x 02.png")
        #expect(stored(page)! == (556, 278))
        #expect(near(colour(page, 10, 100), [0, 128, 0]) && near(colour(page, 540, 10), white, 4))
        // A second time: a folder of its own again, nothing mixed into the first.
        #expect(bench.convert([x], .pdf, .jpg).made == [bench.url("x 2").path])
        #expect(bench.names(bench.url("x 2")) == ["x 01.jpg", "x 02.jpg", "x 03.jpg"])
    }

    @Test func aPDFOfOnePageBecomesOnePicture() {
        let bench = ConvertBench()
        let y = bench.put(Sample.pdf(["only"]), "y.pdf")
        #expect(bench.convert([y], .pdf, .jpg).made == [bench.url("y.jpg").path])
        #expect(stored(bench.url("y.jpg"))! == (556, 278))
    }

    @Test func aTurnedAndCroppedPageIsDrawnAsItIsShown() throws {
        let bench = ConvertBench()
        let doc = try #require(PDFDocument(data: Sample.pdf(["turned"], size: CGSize(width: 300, height: 100))))
        let page = try #require(doc.page(at: 0))
        page.setBounds(CGRect(x: 0, y: 0, width: 150, height: 100), for: .cropBox)
        page.rotation = 90
        let turned = bench.put(try #require(doc.dataRepresentation()), "turned.pdf")
        #expect(bench.convert([turned], .pdf, .png).made.count == 1)
        let made = bench.url("turned.png")
        // 150 × 100 points turned a quarter: 100 wide, 150 high.
        #expect(stored(made)! == (278, 417))
        // The green strip (the page's left) is at the top now.
        #expect(near(colour(made, 139, 10), [0, 128, 0]) && near(colour(made, 139, 400), white, 4))
    }

    @Test func aPDFsTextComesOutAsPlainText() throws {
        let bench = ConvertBench()
        let words = bench.put(Sample.pdf(["apples and pears", "", "plums"]), "words.pdf")
        #expect(bench.convert([words], .pdf, .txt).made == [bench.url("words.txt").path])
        let text = try String(contentsOf: bench.url("words.txt"), encoding: .utf8)
        #expect(text.contains("apples and pears") && text.contains("plums"))
        // One with no text at all says so.
        let blank = bench.put(Sample.pdf(["", ""]), "blank.pdf")
        let out = bench.convert([blank], .pdf, .txt)
        #expect(out.made.isEmpty && out.failed == [blank] && out.why == Tools.Why.noText)
    }

    @Test func aPDFWithAPasswordIsSaidAndNothingIsMade() {
        let bench = ConvertBench()
        let locked = bench.put(Sample.pdf(["secret"], password: "made-up"), "locked.pdf")
        for to in [ConvertTo.png, .txt] {
            let out = bench.convert([locked], .pdf, to)
            #expect(out.made.isEmpty && out.failed == [locked] && out.why == Tools.Why.locked, "\(to)")
        }
        let broken = bench.put(Data("%PDF-1.4 nothing".utf8), "broken.pdf")
        #expect(bench.convert([broken], .pdf, .png).why == Tools.Why.unreadablePDF)
        #expect(bench.names() == ["broken.pdf", "locked.pdf"])
    }

    @Test func aDocumentBecomesAPDFWhoseTextCanBeRead() throws {
        let bench = ConvertBench()
        let long = (1...300).map { "Line \($0) of a long letter about gardens." }.joined(separator: "\n")
        let letter = bench.put(Sample.document("Dear reader,\n" + long, .rtf), "letter.rtf")
        #expect(bench.convert([letter], .document, .pdf).made == [bench.url("letter.pdf").path])
        let pdf = try #require(PDFDocument(url: bench.url("letter.pdf")))
        #expect(pdf.pageCount > 3)
        #expect(pdf.page(at: 0)?.bounds(for: .mediaBox).size.width.rounded() == 595)
        let text = try #require(pdf.string)
        #expect(text.contains("Dear reader") && text.contains("Line 300 of a long letter"))
        // A plain text file that isn't UTF-8 is read all the same.
        let latin = bench.put("Café crème, s'il vous plaît".data(using: .isoLatin1)!, "menu.txt")
        #expect(bench.convert([latin], .document, .pdf).made.count == 1)
        #expect(PDFDocument(url: bench.url("menu.pdf"))?.string?.contains("Café crème") == true)
    }

    /// Page after page it took as long as the pages before it together: this one two minutes.
    @Test func aLongTextIsLaidOutInOneGoAndWhole() throws {
        let bench = ConvertBench()
        let log = bench.put(Data((1...80_000).map { "line \($0) of a log that goes on" }.joined(separator: "\n").utf8), "log.txt")
        let start = Date()
        let out = bench.convert([log], .document, .pdf)
        #expect(Date().timeIntervalSince(start) < 40)
        #expect(out.made == [bench.url("log.pdf").path] && out.failed.isEmpty)
        let pdf = try #require(PDFDocument(url: bench.url("log.pdf")))
        #expect(pdf.pageCount == 1633)
        let second = pdf.page(at: 1)?.string?.split(separator: "\n"), last = pdf.page(at: 1632)?.string?.split(separator: "\n")
        #expect(second?.first == "line 50 of a log that goes on" && second?.count == 49, "the pages break where they did")
        #expect(last?.last == "line 80000 of a log that goes on")
    }

    @Test func aTextOfTooManyPagesIsRefusedAndNotCutShort() throws {
        func text(_ lines: Int, size: CGFloat = 12) -> NSAttributedString {
            NSAttributedString(string: (1...lines).map { "line \($0)" }.joined(separator: "\n"), attributes: [.font: NSFont(name: "Helvetica", size: size)!])
        }
        func pages(_ text: NSAttributedString, most: Int = 3, stop: StopFlag = StopFlag()) throws -> Int {
            PDFDocument(data: try ConvertDocuments.pdf(text, stop: stop, most: most))?.pageCount ?? -1
        }
        #expect(try pages(text(3 * 49)) == 3)
        #expect { try pages(text(3 * 49 + 1)) } throws: { ($0 as? ConvertFailure)?.why == Tools.Why.tooLong(3) }
        #expect(try pages(NSAttributedString(string: "")) == 1, "a text without a word is an empty page")
        #expect(throws: ConvertFailure.self, "letters larger than the page fit nowhere") { try pages(text(2, size: 2000)) }
        // Nor does a table's row that is taller than a page: said at once, not after three thousand pages of trying.
        let table = NSTextTable(), rows = NSMutableAttributedString()
        table.numberOfColumns = 3
        for i in 0..<3 {
            let cell = NSMutableParagraphStyle()
            cell.textBlocks = [NSTextTableBlock(table: table, startingRow: 0, rowSpan: 1, startingColumn: i, columnSpan: 1)]
            let words = (1...200).map { "word\($0)" }.joined(separator: " ") + "\n"
            rows.append(NSAttributedString(string: words, attributes: [.font: NSFont(name: "Helvetica", size: 24)!, .paragraphStyle: cell]))
        }
        let start = Date()
        #expect { try ConvertDocuments.pdf(rows, stop: StopFlag()) } throws: { ($0 as? ConvertFailure)?.why == Tools.Why.failed }
        #expect(Date().timeIntervalSince(start) < 3)
        let stopped = StopFlag()
        stopped.set()
        #expect(throws: ConvertStopped.self) { try pages(text(9), stop: stopped) }
    }

    @Test func aDocumentKeepsItsWordsAsWordRTFAndText() throws {
        let bench = ConvertBench()
        let words = "Minutes of the meeting: tea, biscuits and a plan."
        let doc = bench.put(Sample.document(words, .officeOpenXML), "minutes.docx")
        for to in [ConvertTo.docx, .rtf, .txt] {
            let out = bench.convert([doc], .document, to)
            #expect(out.failed.isEmpty && out.made.count == 1, "\(to)")
        }
        let back = try NSAttributedString(url: bench.url("minutes 2.docx"), options: [.documentType: NSAttributedString.DocumentType.officeOpenXML],
                                          documentAttributes: nil)
        #expect(back.string.contains(words))
        let rtf = try NSAttributedString(url: bench.url("minutes.rtf"), options: [.documentType: NSAttributedString.DocumentType.rtf],
                                         documentAttributes: nil)
        #expect(rtf.string.contains(words))
        #expect(try String(contentsOf: bench.url("minutes.txt"), encoding: .utf8).contains(words))
    }

    @Test func olderWordFilesAndOpenDocumentAreReadToo() throws {
        let bench = ConvertBench()
        let words = "Notes from the allotment society."
        for (name, type) in [("old.doc", NSAttributedString.DocumentType.docFormat), ("open.odt", .openDocument)] {
            let file = bench.put(Sample.document(words, type), name)
            #expect(bench.convert([file], .document, .txt).failed.isEmpty, "\(name)")
            let text = bench.url((name as NSString).deletingPathExtension + ".txt")
            #expect(try String(contentsOf: text, encoding: .utf8).contains(words), "\(name)")
        }
    }

    @Test func aDocumentsPagesBecomePictures() {
        let bench = ConvertBench()
        let note = bench.put(Sample.document("A short note.", .rtf), "note.rtf")
        #expect(bench.convert([note], .document, .png).made == [bench.url("note.png").path])
        #expect(stored(bench.url("note.png"))! == (1654, 2339))
        // An ending AppKit has no reader for is not guessed at.
        let page = bench.put(Data("<html><img src=x></html>".utf8), "page.html")
        #expect(bench.convert([page], .document, .pdf).why == Tools.Why.notThatFormat)
        let garbage = bench.put(Data((0..<200).map { UInt8($0 % 251) }), "garbage.docx")
        #expect(bench.convert([garbage], .document, .pdf).why == Tools.Why.unreadable)
    }
}

// MARK: Sound and video

@Suite struct ConvertingSoundAndFilm {
    @Test func soundBecomesM4AWAVAndFLACOfTheSameLength() throws {
        let bench = ConvertBench()
        try Sample.tone(bench.url("tone.wav"))
        let tone = bench.put(try Data(contentsOf: bench.url("tone.wav")), "tone.wav")
        for to in [ConvertTo.m4a, .flac, .wav] {
            let out = bench.convert([tone], .sound, to)
            #expect(out.failed.isEmpty && out.made.count == 1, "\(to): \(out.why)")
            let made = URL(fileURLWithPath: out.made.first ?? "/")
            let file = try AVAudioFile(forReading: made)
            let wanted = [ConvertTo.m4a: kAudioFormatMPEG4AAC, .flac: kAudioFormatFLAC, .wav: kAudioFormatLinearPCM][to]
            #expect(file.fileFormat.streamDescription.pointee.mFormatID == wanted, "\(to)")
            #expect(abs(Double(file.length) / file.fileFormat.sampleRate - 0.5) < 0.06, "\(to)")
            #expect(abs(seconds(made) - 0.5) < 0.06, "\(to)")
        }
        #expect(bench.names() == ["tone 2.wav", "tone.flac", "tone.m4a", "tone.wav"])
    }

    @Test func macOSCantWriteMP3AndNothingIsTried() {
        let bench = ConvertBench()
        let tone = bench.put(Data("RIFF".utf8), "tone.wav")
        let out = bench.convert([tone], .sound, .mp3)
        #expect(out.failed == [tone] && out.why == Tools.Why.noMP3 && out.made.isEmpty)
        // What a kind can't be made into is said too.
        #expect(bench.convert([tone], .sound, .png).why == Tools.Why.notThatFormat)
    }

    @Test func aFilmBecomesMP4AndASmallerOneAndItsSound() throws {
        let bench = ConvertBench()
        try Sample.film(bench.root.appendingPathComponent("big.mov"), 1600, 900, sound: true)
        let big = bench.put(try Data(contentsOf: bench.root.appendingPathComponent("big.mov")), "big.mov")

        #expect(bench.convert([big], .video, .mp4).made == [bench.url("big.mp4").path])
        #expect(filmSize(bench.url("big.mp4")) == CGSize(width: 1600, height: 900))
        #expect(abs(seconds(bench.url("big.mp4")) - 1) < 0.15)

        #expect(bench.convert([big], .video, .mp4Small).made == [bench.url("big 2.mp4").path])
        let small = bench.url("big 2.mp4")
        #expect(filmSize(small) == CGSize(width: 1280, height: 720))
        #expect(abs(seconds(small) - 1) < 0.15)
        #expect(AVURLAsset(url: small).tracks(withMediaType: .audio).count == 1)

        #expect(bench.convert([big], .video, .m4a).made == [bench.url("big.m4a").path])
        #expect(abs(seconds(bench.url("big.m4a")) - 1) < 0.15)

        // Filmed upright: the smaller one is upright too, its short side the width.
        try Sample.film(bench.root.appendingPathComponent("upright.mov"), 1600, 900, sound: false, turned: true)
        let upright = bench.put(try Data(contentsOf: bench.root.appendingPathComponent("upright.mov")), "upright.mov")
        #expect(filmSize(URL(fileURLWithPath: upright)) == CGSize(width: 900, height: 1600))
        #expect(bench.convert([upright], .video, .mp4Small).made == [bench.url("upright.mp4").path])
        #expect(filmSize(bench.url("upright.mp4")) == CGSize(width: 720, height: 1280))
    }

    @Test func aSmallFilmIsNotBlownUpAndAFilmWithoutSoundSaysSo() throws {
        let bench = ConvertBench()
        try Sample.film(bench.root.appendingPathComponent("tiny.mov"), 320, 240, sound: false)
        let tiny = bench.put(try Data(contentsOf: bench.root.appendingPathComponent("tiny.mov")), "tiny.mov")
        #expect(bench.convert([tiny], .video, .mp4Small).made == [bench.url("tiny.mp4").path])
        #expect(filmSize(bench.url("tiny.mp4")) == CGSize(width: 320, height: 240))
        let out = bench.convert([tiny], .video, .wav)
        #expect(out.made.isEmpty && out.failed == [tiny] && out.why == Tools.Why.noSound)
    }
}

// MARK: Stopping, folders and LibreOffice

@Suite struct ConvertingSafely {
    @Test func stoppedBeforeItBeginsNothingIsMade() {
        let bench = ConvertBench()
        let a = bench.put(Sample.png(20, 20), "a.png"), b = bench.put(Sample.png(20, 20), "b.png")
        let stop = StopFlag()
        stop.set()
        let out = bench.convert([a, b], .picture, .jpg, stop: stop)
        #expect(out.stopped && out.made.isEmpty && out.failed.isEmpty)
        #expect(bench.names() == ["a.png", "b.png"])
    }

    @Test func stoppedHalfWayWhatWasFinishedStaysAndNothingElseIsLeft() throws {
        let bench = ConvertBench()
        let first = bench.put(Sample.pdf(["one", "two"]), "first.pdf")
        let second = bench.put(Sample.pdf(Array(repeating: "page", count: 6)), "second.pdf")
        let stop = StopFlag()
        // Half way into the second file's pages.
        let out = bench.convert([first, second], .pdf, .png, stop: stop, progress: { if $0 > 0.7 { stop.set() } })
        #expect(out.stopped && out.made == [bench.url("first").path] && out.failed.isEmpty)
        #expect(bench.names() == ["first", "first.pdf", "second.pdf"])
    }

    @Test func aFilmStoppedWhileItIsMadeLeavesNothing() throws {
        let bench = ConvertBench()
        try Sample.film(bench.root.appendingPathComponent("f.mov"), 640, 360, sound: true)
        let f = bench.put(try Data(contentsOf: bench.root.appendingPathComponent("f.mov")), "f.mov")
        for to in [ConvertTo.mp4, .mp4Small, .wav] {
            let stop = StopFlag()
            let out = bench.convert([f], .video, to, stop: stop, progress: { if $0 > 0 { stop.set() } })
            #expect(out.stopped && out.made.isEmpty && out.failed.isEmpty, "\(to)")
        }
        #expect(bench.names() == ["f.mov"])
    }

    @Test func aFolderThatCantBeWrittenToAsksForAnother() throws {
        let bench = ConvertBench()
        let a = bench.put(Sample.png(20, 20), "a.png")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: bench.user.path)
        let out = bench.convert([a], .picture, .jpg)
        #expect(out.needsFolder && out.failed == [a] && out.why == Tools.Why.cantWriteFolder && out.made.isEmpty)
        #expect(bench.names() == ["a.png"])
        // One that stops being writable while the work is done: the same, and nothing is left.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bench.user.path)
        let late = bench.convert([a], .picture, .jpg, progress: { p in
            if p >= 0.5 { try? FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: bench.user.path) }
        })
        #expect(late.needsFolder && late.failed == [a] && late.made.isEmpty)
        #expect(bench.names() == ["a.png"])
    }

    @Test func aChosenFolderGetsTheResultAndASystemPlaceIsRefused() throws {
        let bench = ConvertBench()
        let a = bench.put(Sample.png(20, 20), "a.png")
        let chosen = bench.root.appendingPathComponent("chosen", isDirectory: true)
        try FileManager.default.createDirectory(at: chosen, withIntermediateDirectories: true)
        #expect(bench.convert([a], .picture, .jpg, into: chosen).made == [chosen.appendingPathComponent("a.jpg").path])
        #expect(bench.names() == ["a.png"] && bench.names(chosen) == ["a.jpg"])
        // The gate says no to the system's places, whoever chose them: nothing is even tried.
        let system = bench.convert([a], .picture, .jpg, into: URL(fileURLWithPath: "/usr/local/bin"))
        #expect(system.needsFolder && system.made.isEmpty && system.failed == [a] && system.why == Tools.Why.cantWriteFolder)
        let missing = bench.convert([a], .picture, .jpg, into: bench.root.appendingPathComponent("nowhere"))
        #expect(missing.needsFolder && missing.made.isEmpty)
        #expect(bench.names() == ["a.png"])
    }

    @Test func aFileWithoutANameOfItsOwnIsNamedByWhatIsThere() {
        let bench = ConvertBench()
        let hidden = bench.put(Sample.png(20, 20), ".png")
        // Its name has no dot at the start on the way out: no hidden file is made.
        #expect(bench.convert([hidden], .picture, .jpg).made == [bench.url("png.jpg").path])
    }
}

@Suite struct ConvertingOnTheMainThread {
    @MainActor @Test func nothingIsConvertedOnTheMainThread() {
        let bench = ConvertBench()
        let a = bench.put(Sample.png(20, 20), "a.png")
        #expect(Thread.isMainThread)
        let out = bench.convert([a], .picture, .jpg)
        #expect(out.made.isEmpty && out.failed == [a] && out.why == Tools.Why.failed)
        #expect(bench.names() == ["a.png"])
    }
}

@Suite struct ConvertingWithLibreOffice {
    /// What LibreOffice was asked, as the test playing it saw it.
    final class Asked {
        var arguments: [String] = []
        var copy: Data?
        var copyInWork = false
        var profileThere = false
    }

    /// Plays LibreOffice: checks where it was asked to work, then writes `files` into the folder it was given.
    func playing(_ bench: ConvertBench, _ asked: Asked, _ files: [String: Data], end: RunResult = RunResult()) {
        bench.runner.tools = [.soffice]
        bench.runner.answer = { tool, args, folder, _ in
            #expect(tool == .soffice)
            asked.arguments = args
            let fm = FileManager.default
            let work = folder.path
            if let file = args.last {
                asked.copy = fm.contents(atPath: file)
                asked.copyInWork = file.hasPrefix(work + "/") && FileGate.resolved(URL(fileURLWithPath: work)).path.hasPrefix(bench.gate.tempDir.path)
            }
            if let env = args.first, env.hasPrefix("-env:UserInstallation="), let url = URL(string: String(env.dropFirst(22))) {
                asked.profileThere = url.isFileURL && url.path.hasPrefix(work + "/") && fm.fileExists(atPath: url.path)
            }
            if let i = args.firstIndex(of: "--outdir"), i + 1 < args.count {
                for (name, data) in files { try? data.write(to: URL(fileURLWithPath: args[i + 1]).appendingPathComponent(name)) }
            }
            return end
        }
    }

    @Test func aSpreadsheetBecomesAFileForEachSheet() throws {
        let bench = ConvertBench()
        let sheet = bench.put(Data("made-up spreadsheet".utf8), "prices.xlsx")
        let asked = Asked()
        playing(bench, asked, ["source-May.csv": Data("a,1\n".utf8), "source-June.csv": Data("b,2\n".utf8)])
        let out = bench.convert([sheet], .sheet, .csv)
        #expect(out.made == [bench.url("prices").path] && out.failed.isEmpty)
        #expect(bench.names(bench.url("prices")) == ["prices - June.csv", "prices - May.csv"])
        #expect(FileManager.default.contents(atPath: bench.url("prices/prices - May.csv").path) == Data("a,1\n".utf8))
        // It worked on a copy in Condu's own folder, with settings of its own there.
        #expect(asked.copy == Data("made-up spreadsheet".utf8) && asked.copyInWork && asked.profileThere)
        #expect(Array(asked.arguments[1...3]) == ["--headless", "--norestore", "--nolockcheck"])
        #expect(asked.arguments.contains("--convert-to") && asked.arguments.contains { $0.hasPrefix("csv:") && $0.hasSuffix(",-1") })
        #expect(!asked.arguments.contains(sheet) && !asked.arguments.contains { $0.hasPrefix("--infilter") })
        #expect(bench.runner.ran.count == 1)
    }

    @Test func aLinkedFileIsWorkedOnAsACopyToo() throws {
        let bench = ConvertBench(), fm = FileManager.default
        let real = bench.put(Data("made-up spreadsheet".utf8), "far/prices.xlsx")
        let absolute = bench.url("absolute.xlsx"), relative = bench.url("relative.xlsx")
        try fm.createSymbolicLink(atPath: absolute.path, withDestinationPath: real)
        try fm.createSymbolicLink(atPath: relative.path, withDestinationPath: "far/prices.xlsx")
        for link in [absolute, relative] {
            let asked = Asked()
            var kind: FileAttributeType?
            playing(bench, asked, ["source.pdf": Sample.pdf(["one"])])
            let play = bench.runner.answer
            bench.runner.answer = { tool, args, folder, stop in
                kind = args.last.flatMap { try? fm.attributesOfItem(atPath: $0)[.type] as? FileAttributeType }
                return play?(tool, args, folder, stop)
            }
            let out = bench.convert([link.path], .sheet, .pdf)
            #expect(kind == .typeRegular && asked.copy == Data("made-up spreadsheet".utf8), "\(link.lastPathComponent)")
            #expect(out.made == [link.deletingPathExtension().appendingPathExtension("pdf").path], "beside the link, by its name")
        }
    }

    @Test func oneFileOutIsOneFileAndSlidesBecomePictures() throws {
        let bench = ConvertBench()
        let one = bench.put(Data("one sheet".utf8), "one.ods")
        playing(bench, Asked(), ["source.csv": Data("x\n".utf8)])
        #expect(bench.convert([one], .sheet, .csv).made == [bench.url("one.csv").path])

        let deck = bench.put(Data("made-up slides".utf8), "deck.pptx")
        let asked = Asked()
        playing(bench, asked, ["source.pdf": Sample.pdf(["first slide", "second slide"], size: CGSize(width: 160, height: 90))])
        #expect(bench.convert([deck], .slides, .png).made == [bench.url("deck").path])
        #expect(bench.names(bench.url("deck")) == ["deck 01.png", "deck 02.png"])
        #expect(asked.arguments.contains("pdf"))
        #expect(bench.convert([deck], .slides, .pdf).made == [bench.url("deck.pdf").path])
    }

    @Test func aPDFIsReadAsTextForWord() {
        let bench = ConvertBench()
        let pdf = bench.put(Sample.pdf(["words"]), "words.pdf")
        let asked = Asked()
        playing(bench, asked, ["source.docx": Data("made-up word file".utf8)])
        #expect(bench.convert([pdf], .pdf, .docx).made == [bench.url("words.docx").path])
        #expect(asked.arguments.contains("--infilter=writer_pdf_import") && asked.arguments.contains("docx"))
    }

    @Test func whatGoesWrongWithLibreOfficeIsSaidAndLeavesNothing() {
        let bench = ConvertBench()
        let sheet = bench.put(Data("sheet".utf8), "s.xlsx")
        let half = ["source.pdf": Data("half a file".utf8)]
        let cases: [(RunResult, String)] = [
            (RunResult(end: .timedOut, status: 15), Tools.Why.officeTooLong),
            (RunResult(end: .exited, status: 1), Tools.Why.officeFailed),
        ]
        for (end, why) in cases {
            playing(bench, Asked(), half, end: end)
            let out = bench.convert([sheet], .sheet, .pdf)
            #expect(out.made.isEmpty && out.failed == [sheet] && out.why == why)
        }
        playing(bench, Asked(), [:])
        #expect(bench.convert([sheet], .sheet, .pdf).why == Tools.Why.nothingCameOut)
        // Stopped while it works.
        let stop = StopFlag()
        playing(bench, Asked(), half, end: RunResult(end: .stopped, status: 15))
        bench.runner.answer = { [answer = bench.runner.answer] tool, args, folder, flag in
            stop.set()
            return answer?(tool, args, folder, flag)
        }
        let stopped = bench.convert([sheet], .sheet, .pdf, stop: stop)
        #expect(stopped.stopped && stopped.made.isEmpty && stopped.failed.isEmpty)
        // Couldn't be started at all.
        bench.runner.answer = { _, _, _, _ in nil }
        #expect(bench.convert([sheet], .sheet, .pdf).why == Tools.Why.officeFailed)
        #expect(bench.names() == ["s.xlsx"])
    }

    @Test func withoutLibreOfficeItSaysSoAndStartsNothing() {
        let bench = ConvertBench()
        let sheet = bench.put(Data("sheet".utf8), "s.xlsx"), pdf = bench.put(Sample.pdf(["x"]), "x.pdf")
        #expect(!bench.converter.hasOffice)
        for (file, kind, to) in [(sheet, FileKind.sheet, ConvertTo.csv), (pdf, .pdf, .docx), (sheet, .slides, .png)] {
            let out = bench.convert([file], kind, to)
            #expect(out.failed == [file] && out.why == Tools.Why.needsOffice && out.made.isEmpty)
        }
        #expect(bench.runner.ran.isEmpty)
    }
}

@Suite struct TheConverterStandIn {
    @Test func itMakesNothingAndRemembersWhatWasAsked() {
        let fake = ScriptedConverter()
        fake.parts = [0.5, 1]
        var told: [Double] = []
        let out = fake.convert(["/made/up/a.png", "/made/up/b.png"], kind: .picture, to: .pdf, into: nil, stop: StopFlag()) { told.append($0) }
        #expect(out.made == ["/made/up/a.pdf"] && told == [0.5, 1])
        #expect(!FileManager.default.fileExists(atPath: "/made/up/a.pdf"))
        fake.outcome = { files, _, _, _ in ConvertOutcome(failed: files, why: Tools.Why.noMP3) }
        #expect(fake.convert(["/made/up/c.wav"], kind: .sound, to: .mp3, into: URL(fileURLWithPath: "/x"), stop: StopFlag()) { _ in }.why
            == Tools.Why.noMP3)
        #expect(fake.asked.map(\.to) == [.pdf, .mp3] && fake.asked[1].folder?.path == "/x" && !fake.hasOffice)
    }

    @Test func theAppsConverterIsTheRealOneWithTheRunnerItIsGiven() {
        // (The tests' own host gets a stand-in, so no tab's test converts by accident; the app gets this.)
        let host = FakeHost()
        #expect(host.services.converter(host.gate) is ScriptedConverter)
        let services = Services()
        services.slots["runner"] = ScriptedRunner() as Runner
        #expect(services.converter(host.gate) is MacConverter)
        #expect(!services.converter(host.gate).hasOffice)
    }
}
