import Foundation
import Testing
@testable import ConduCore

@Suite struct ToolsKindTests {
    @Test func anEndingIsLowercaseAndWithoutItsDot() {
        #expect(Tools.ending("Holiday.JPG") == "jpg")
        #expect(Tools.ending("/a/b.c/report.tar.PDF") == "pdf")
    }

    @Test func aNameWithoutAnEndingHasNone() {
        #expect(Tools.ending("README") == "")
        #expect(Tools.ending("") == "")
        #expect(Tools.ending("holiday.") == "")
        #expect(Tools.ending("/pics.d/holiday") == "")
    }

    @Test func aHiddenFileIsNotAnEnding() {
        #expect(Tools.ending(".png") == "")
        #expect(Tools.kind(of: ".png") == nil)
    }

    @Test func everyKindIsFoundByItsEnding() {
        #expect(Tools.kind(of: "a.PNG") == .picture)
        #expect(Tools.kind(of: "a.heic") == .picture)
        #expect(Tools.kind(of: "a.flac") == .sound)
        #expect(Tools.kind(of: "a.mov") == .video)
        #expect(Tools.kind(of: "a.docx") == .document)
        #expect(Tools.kind(of: "a.txt") == .document)
        #expect(Tools.kind(of: "a.pdf") == .pdf)
        #expect(Tools.kind(of: "a.csv") == .sheet)
        #expect(Tools.kind(of: "a.odp") == .slides)
        #expect(Tools.kind(of: "a.zip") == nil)
        #expect(Tools.kind(of: "a") == nil)
    }

    @Test func theListOfEndingsHoldsEveryKindAndNoEndingTwice() {
        let all = Tools.endings
        #expect(all.contains("pdf"))
        #expect(all.contains("webp") && all.contains("caf") && all.contains("3gp") && all.contains("odt") && all.contains("ods") && all.contains("pps"))
        #expect(Set(all).count == all.count)
        #expect(all.allSatisfy { Tools.kind(of: "x." + $0) != nil })
    }

    @Test func filesOfTheFirstConvertibleKindAreConvertedTogether() {
        let t = Tools.together(["notes.zip", "a.png", "b.mp4", "c.JPG", "d.pdf"])
        #expect(t?.kind == .picture)
        #expect(t?.files == ["a.png", "c.JPG"])
    }

    @Test func nothingIsConvertedTogetherWhenNothingCanBe() {
        #expect(Tools.together(["a.zip", "b", ".png"]) == nil)
        #expect(Tools.together([]) == nil)
    }
}

@Suite struct ToolsOffersTests {
    private func offers(_ kind: FileKind, _ files: [String], office: Bool = true) -> [ConvertTo] {
        Tools.offers(kind, files, office: office)
    }

    @Test func aPictureOfAnotherFormatGetsEveryButtonInOrder() {
        #expect(offers(.picture, ["a.gif"]) == [.png, .jpg, .heic, .pdf, .tiff, .bmp])
    }

    @Test func aSoundOffersTheFourFormats() {
        #expect(offers(.sound, ["a.aiff"]) == [.m4a, .wav, .flac, .mp3])
    }

    @Test func aVideoOffersFilmsAndSound() {
        #expect(offers(.video, ["a.mov"]) == [.mp4, .mp4Small, .m4a, .wav, .mp3])
    }

    @Test func aDocumentOffersPdfAndPicturesWithOrWithoutOffice() {
        let all: [ConvertTo] = [.pdf, .docx, .txt, .rtf, .jpg, .png]
        #expect(offers(.document, ["a.doc"], office: true) == all)
        #expect(offers(.document, ["a.doc"], office: false) == all)
    }

    @Test func aPdfIntoWordNeedsOffice() {
        #expect(offers(.pdf, ["a.pdf"], office: true) == [.docx, .txt, .jpg, .png])
        #expect(offers(.pdf, ["a.pdf"], office: false) == [.txt, .jpg, .png])
    }

    @Test func sheetsAndSlidesOfferNothingWithoutOffice() {
        #expect(offers(.sheet, ["a.xls"], office: false) == [])
        #expect(offers(.slides, ["a.ppt"], office: false) == [])
        #expect(offers(.sheet, ["a.xls"]) == [.pdf, .xlsx, .csv])
        #expect(offers(.slides, ["a.ppt"]) == [.pdf, .pptx, .jpg, .png])
    }

    @Test func theFormatAllFilesHaveIsNotOffered() {
        #expect(offers(.picture, ["a.png", "b.PNG"]) == [.jpg, .heic, .pdf, .tiff, .bmp])
        #expect(offers(.document, ["a.txt"]) == [.pdf, .docx, .rtf, .jpg, .png])
        #expect(offers(.sheet, ["a.csv"]) == [.pdf, .xlsx])
    }

    @Test func jpegIsAJpgTifIsATiffAndHeifIsAHeic() {
        #expect(offers(.picture, ["a.jpeg", "b.jpg"]) == [.png, .heic, .pdf, .tiff, .bmp])
        #expect(offers(.picture, ["a.jpeg"]).contains(.jpg) == false)
        #expect(offers(.picture, ["a.tif"]).contains(.tiff) == false)
        #expect(offers(.picture, ["a.heif", "b.heic"]).contains(.heic) == false)
    }

    @Test func aFormatOnlySomeFilesHaveIsStillOffered() {
        let o = offers(.picture, ["a.png", "b.jpg"])
        #expect(o.contains(.png) && o.contains(.jpg))
    }

    @Test func aSmallerFilmOfAnMp4MakesSense() {
        #expect(offers(.video, ["a.mp4"]) == [.mp4Small, .m4a, .wav, .mp3])
        #expect(offers(.video, ["a.mp4", "b.MP4"]).contains(.mp4Small))
    }

    @Test func mp3StaysInTheListAndIsMarkedUnavailable() {
        #expect(offers(.sound, ["a.wav"]).contains(.mp3))
        #expect(Tools.unavailable == [.mp3])
    }

    @Test func everyFormatHasALabelAndOnlyTextIsTranslated() {
        let expected: [ConvertTo: String] = [
            .png: "PNG", .jpg: "JPG", .heic: "HEIC", .tiff: "TIFF", .bmp: "BMP", .pdf: "PDF",
            .mp4: "MP4", .mp4Small: "MP4 720p", .m4a: "M4A", .wav: "WAV", .flac: "FLAC", .mp3: "MP3",
            .docx: "Word", .rtf: "RTF", .xlsx: "Excel", .csv: "CSV", .pptx: "PowerPoint",
        ]
        for (to, label) in expected { #expect(Tools.label(to) == label) }
        #expect(Tools.label(.txt) == tr("Text"))
        #expect(ConvertTo.allCases.allSatisfy { !Tools.label($0).isEmpty })
    }
}

@Suite struct ToolsWordsTests {
    @Test func oneFileIsCalledByItsName() {
        #expect(Tools.called(.picture, ["/Users/x/Pictures/holiday.png"]) == "holiday.png")
    }

    @Test func manyFilesAreCountedByKind() {
        let four = ["a", "b", "c", "d"]
        #expect(Tools.called(.picture, four) == "4 pictures")
        #expect(Tools.called(.sound, four) == "4 sound files")
        #expect(Tools.called(.video, four) == "4 videos")
        #expect(Tools.called(.document, four) == "4 documents")
        #expect(Tools.called(.pdf, four) == "4 PDFs")
        #expect(Tools.called(.sheet, four) == "4 spreadsheets")
        #expect(Tools.called(.slides, four) == "4 presentations")
    }

    @Test func whatWasMadeIsToldByNameOrByCount() {
        #expect(Tools.madeText(["/a/b/holiday.jpg"]) == "Saved as holiday.jpg")
        #expect(Tools.madeText(["/a/1.jpg", "/a/2.jpg", "/a/3.jpg", "/a/4.jpg"]) == "4 files saved")
        #expect(Tools.madeText(["/a/1.jpg", "/a/2.jpg"]) == "2 files saved")
    }

    @Test func theLineUnderItNamesWhatWasNotConverted() {
        #expect(Tools.restText(ConvertOutcome(made: ["/a/x.pdf"])) == "Next to the original, which is unchanged")
        #expect(Tools.restText(ConvertOutcome(stopped: true)) == "Stopped; the rest wasn't converted")
        #expect(Tools.restText(ConvertOutcome(made: ["/a/x.pdf"], failed: ["/a/b/report.docx"])) == "Not converted: report.docx")
        #expect(Tools.restText(ConvertOutcome(failed: ["/a/one.png", "/a/two.png", "/a/three.png"])) == "Not converted: one.png and 2 more")
    }

    @Test func aFailureMentionedBeforeAStopIsStillTold() {
        #expect(Tools.restText(ConvertOutcome(failed: ["/a/one.png"], stopped: true)) == "Not converted: one.png")
    }
}

@Suite struct ToolsScreenshotTests {
    private func calendar(_ zone: String) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        return c
    }

    private func utc(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
    }

    @Test func aScreenshotIsNamedTheWayMacOSDoes() {
        // 00:45:12 UTC is 03:45:12 in Istanbul (UTC+3).
        let date = utc(2026, 12, 7, 0, 45, 12)
        #expect(Tools.shotName(date, calendar: calendar("Europe/Istanbul")) == "Screenshot 2026-12-07 at 03.45.12")
        #expect(Tools.shotName(date, calendar: calendar("UTC")) == "Screenshot 2026-12-07 at 00.45.12")
    }

    @Test func singleDigitsAreFilledWithZeros() {
        #expect(Tools.shotName(utc(2026, 3, 5, 1, 2, 3), calendar: calendar("UTC")) == "Screenshot 2026-03-05 at 01.02.03")
    }

    @Test func theTimeZoneMovesTheDay() {
        let date = utc(2026, 12, 31, 23, 30, 0)
        #expect(Tools.shotName(date, calendar: calendar("UTC")) == "Screenshot 2026-12-31 at 23.30.00")
        #expect(Tools.shotName(date, calendar: calendar("Europe/Istanbul")) == "Screenshot 2027-01-01 at 02.30.00")
    }

    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: s) }

    @Test func theNewestPicturesComeFirst() {
        let files = [(path: "/s/old.png", changed: at(10)), (path: "/s/new.png", changed: at(30)), (path: "/s/mid.png", changed: at(20))]
        #expect(Tools.newest(files, most: 5) == ["/s/new.png", "/s/mid.png", "/s/old.png"])
    }

    @Test func onlyPngsCountWhateverTheirCase() {
        let files = [(path: "/s/a.PNG", changed: at(1)), (path: "/s/b.jpg", changed: at(9)), (path: "/s/c", changed: at(8)), (path: "/s/.png", changed: at(7))]
        #expect(Tools.newest(files, most: 5) == ["/s/a.PNG"])
    }

    @Test func atMostTheAskedNumberIsGivenAndNeverLessThanNothing() {
        let files = (1...5).map { (path: "/s/\($0).png", changed: at(Double($0))) }
        #expect(Tools.newest(files, most: 2) == ["/s/5.png", "/s/4.png"])
        #expect(Tools.newest(files, most: 0) == [])
        #expect(Tools.newest(files, most: -3) == [])
        #expect(Tools.newest([], most: 2) == [])
    }

    @Test func picturesChangedAtTheSameMomentKeepTheirOrder() {
        let files = [(path: "/s/b.png", changed: at(5)), (path: "/s/a.png", changed: at(5))]
        #expect(Tools.newest(files, most: 2) == ["/s/b.png", "/s/a.png"])
    }

    private let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
    private let data = URL(fileURLWithPath: "/tmp/condu-data", isDirectory: true)

    @Test func theUsualPlaceIsPicturesScreenshotsForTheUsualDataFolder() {
        #expect(Tools.shotFolder("", home: home, dataDir: data, usualData: true).path == "/Users/someone/Pictures/Screenshots")
    }

    @Test func aTestsConduNeverWritesIntoThePicturesFolder() {
        #expect(Tools.shotFolder("", home: home, dataDir: data, usualData: false).path == "/tmp/condu-data/screenshots")
    }

    @Test func aTildeMeansTheHomeFolder() {
        for usual in [true, false] {
            #expect(Tools.shotFolder("~/Desktop/Shots", home: home, dataDir: data, usualData: usual).path == "/Users/someone/Desktop/Shots")
            #expect(Tools.shotFolder("~", home: home, dataDir: data, usualData: usual).path == "/Users/someone")
        }
    }

    @Test func aFullPathIsItself() {
        for usual in [true, false] {
            #expect(Tools.shotFolder("/Volumes/Stick/x", home: home, dataDir: data, usualData: usual).path == "/Volumes/Stick/x")
        }
    }

    @Test func aPathThatStartsNowhereIsTheUsualPlace() {
        #expect(Tools.shotFolder("Shots", home: home, dataDir: data, usualData: true).path == "/Users/someone/Pictures/Screenshots")
        #expect(Tools.shotFolder("  ", home: home, dataDir: data, usualData: false).path == "/tmp/condu-data/screenshots")
    }
}

@Suite struct ToolsFittedTests {
    private let room = Rect(x: 10, y: 20, w: 200, h: 100)

    @Test func aWidePictureFillsTheWidthAndSitsInTheMiddle() {
        #expect(Tools.fitted(w: 400, h: 100, in: room) == Rect(x: 10, y: 45, w: 200, h: 50))
    }

    @Test func aTallPictureFillsTheHeightAndSitsInTheMiddle() {
        #expect(Tools.fitted(w: 100, h: 400, in: room) == Rect(x: 97.5, y: 20, w: 25, h: 100))
    }

    @Test func aSmallPictureIsNotBlownUp() {
        #expect(Tools.fitted(w: 40, h: 20, in: room) == Rect(x: 90, y: 60, w: 40, h: 20))
    }

    @Test func aPictureWithNoSizeDoesNotDivideByZero() {
        let r = Tools.fitted(w: 0, h: 0, in: room)
        #expect(r.w.isFinite && r.h.isFinite && r.x.isFinite && r.y.isFinite)
        #expect(r.w <= room.w && r.h <= room.h)
        let flat = Tools.fitted(w: 100, h: 0, in: room)
        #expect(flat.w.isFinite && flat.h.isFinite)
    }

    @Test func aRoomWithNoSizeGivesNothing() {
        let r = Tools.fitted(w: 100, h: 50, in: Rect(x: 5, y: 5, w: 0, h: 0))
        #expect(r.w == 0 && r.h == 0)
    }
}

@Suite struct ConvertWorkTests {
    private func made(_ names: [String], failed: [String] = []) -> ConvertOutcome {
        ConvertOutcome(made: names, failed: failed)
    }

    @Test func itStartsEmptyWithNothingToSay() {
        let w = ConvertWork()
        #expect(w.state == .empty)
        #expect(w.trouble == nil)
        #expect(w.isRunning == false)
    }

    @Test func filesOfOneKindBecomeReady() {
        var w = ConvertWork()
        w.take(["a.png", "b.mp4", "c.jpg"])
        #expect(w.state == .ready(kind: .picture, files: ["a.png", "c.jpg"]))
        #expect(w.trouble == nil)
    }

    @Test func filesThatCantBeConvertedChangeNothingButTheTrouble() {
        var w = ConvertWork()
        w.take(["a.png"])
        w.take(["a.zip"])
        #expect(w.state == .ready(kind: .picture, files: ["a.png"]))
        #expect(w.trouble == "That kind of file can't be converted")
        w.take(["b.wav"])
        #expect(w.state == .ready(kind: .sound, files: ["b.wav"]))
        #expect(w.trouble == nil)
    }

    @Test func nothingIsStartedWhenNothingIsReady() {
        var w = ConvertWork()
        let r1 = w.start(.png)
        #expect(r1 == nil)
        #expect(w.state == .empty)
    }

    @Test func jobsAreNumberedFromOne() {
        var w = ConvertWork()
        w.take(["a.png"])
        let r2 = w.start(.jpg)
        #expect(r2 == 1)
        #expect(w.isRunning)
        #expect(w.state == .running(job: 1, to: .jpg, part: 0, kind: .picture, files: ["a.png"]))
        let r3 = w.start(.png)
        #expect(r3 == nil)
        let r4 = w.finished(job: 1, ConvertOutcome(stopped: true))
        #expect(r4 == .stopped)
        let r5 = w.start(.png)
        #expect(r5 == 2)
    }

    @Test func mp3CantBeStarted() {
        var w = ConvertWork()
        w.take(["a.wav"])
        let r6 = w.start(.mp3)
        #expect(r6 == nil)
        #expect(w.state == .ready(kind: .sound, files: ["a.wav"]))
        let r7 = w.start(.m4a)
        #expect(r7 == 1)
    }

    @Test func progressIsClampedAndSaysWhetherItChanged() {
        var w = ConvertWork()
        w.take(["a.png"])
        let job = w.start(.jpg)!
        let r8 = w.progress(job: job, 0.4)
        #expect(r8)
        let r9 = w.progress(job: job, 0.4)
        #expect(r9 == false)
        let r10 = w.progress(job: job, 7)
        #expect(r10)
        #expect(w.state == .running(job: job, to: .jpg, part: 1, kind: .picture, files: ["a.png"]))
        let r11 = w.progress(job: job, -2)
        #expect(r11)
        #expect(w.state == .running(job: job, to: .jpg, part: 0, kind: .picture, files: ["a.png"]))
    }

    @Test func progressOfAnotherJobIsIgnored() {
        var w = ConvertWork()
        let r12 = w.progress(job: 1, 0.5)
        #expect(r12 == false)
        w.take(["a.png"])
        let job = w.start(.jpg)!
        let r13 = w.progress(job: job + 1, 0.5)
        #expect(r13 == false)
        #expect(w.state == .running(job: job, to: .jpg, part: 0, kind: .picture, files: ["a.png"]))
    }

    @Test func aFinishedJobShowsWhatWasMade() {
        var w = ConvertWork()
        w.take(["a.png"])
        let job = w.start(.jpg)!
        let outcome = made(["a.jpg"])
        let r14 = w.finished(job: job, outcome)
        #expect(r14 == .converted)
        #expect(w.state == .done(outcome))
        #expect(w.isRunning == false)
        #expect(w.trouble == nil)
    }

    @Test func aPartlyFinishedJobIsToldApart() {
        var w = ConvertWork()
        w.take(["a.png", "b.png"])
        let job = w.start(.jpg)!
        let outcome = made(["a.jpg"], failed: ["b.png"])
        let r15 = w.finished(job: job, outcome)
        #expect(r15 == .partly)
        #expect(w.state == .done(outcome))
    }

    @Test func aFailedJobGoesBackToReadyWithItsReason() {
        var w = ConvertWork()
        w.take(["a.png"])
        let job = w.start(.heic)!
        let outcome = ConvertOutcome(failed: ["a.png"], why: "Couldn't read it")
        let r16 = w.finished(job: job, outcome)
        #expect(r16 == .failed)
        #expect(w.state == .ready(kind: .picture, files: ["a.png"]))
        #expect(w.trouble == "Couldn't read it")
        // Another format may still work, and starting clears the reason.
        let r17 = w.start(.png)
        #expect(r17 == 2)
        #expect(w.trouble == nil)
    }

    @Test func aFolderThatCantBeWrittenToIsRememberedUntilTheNextTry() {
        var work = ConvertWork()
        work.take(["/photos/holiday.png"])
        let job = work.start(.jpg)
        let ended = work.finished(job: job ?? 0, ConvertOutcome(failed: ["/photos/holiday.png"], why: "no room", needsFolder: true))
        #expect(ended == .failed && work.needsFolder && work.trouble == "no room")
        // Closing the tab forgets the words, not that another folder is needed; the next try starts clean.
        work.forgetTrouble()
        #expect(work.needsFolder)
        _ = work.start(.jpg)
        #expect(!work.needsFolder)
    }

    @Test func aStoppedJobSaysNothing() {
        var w = ConvertWork()
        w.take(["a.png"])
        let job = w.start(.jpg)!
        let r18 = w.finished(job: job, ConvertOutcome(failed: ["a.png"], why: "x", stopped: true))
        #expect(r18 == .stopped)
        #expect(w.state == .ready(kind: .picture, files: ["a.png"]))
        #expect(w.trouble == nil)
    }

    @Test func aStoppedJobThatMadeSomethingStillShowsIt() {
        var w = ConvertWork()
        w.take(["a.png", "b.png"])
        let job = w.start(.jpg)!
        let outcome = ConvertOutcome(made: ["a.jpg"], stopped: true)
        let r19 = w.finished(job: job, outcome)
        #expect(r19 == .converted)
        #expect(w.state == .done(outcome))
    }

    @Test func anOldJobsEndChangesNothing() {
        var w = ConvertWork()
        w.take(["a.png"])
        let first = w.start(.jpg)!
        _ = w.finished(job: first, ConvertOutcome(stopped: true))
        let second = w.start(.png)!
        let before = w
        let r20 = w.finished(job: first, made(["old.jpg"]))
        #expect(r20 == nil)
        #expect(w == before)
        let r21 = w.finished(job: second + 5, made(["x.jpg"]))
        #expect(r21 == nil)
        #expect(w == before)
    }

    @Test func aJobThatEndsWhenNothingRunsIsIgnored() {
        var w = ConvertWork()
        let r22 = w.finished(job: 1, made(["a.jpg"]))
        #expect(r22 == nil)
        #expect(w.state == .empty)
    }

    @Test func filesDroppedWhileRunningWaitTheirTurn() {
        var w = ConvertWork()
        w.take(["a.png"])
        _ = w.start(.jpg)
        let running = w.state
        w.take(["b.wav"])
        #expect(w.state == running)
        #expect(w.trouble == "Wait for this one first")
    }

    @Test func newFilesReplaceAFinishedOne() {
        var w = ConvertWork()
        w.take(["a.png"])
        let job = w.start(.jpg)!
        _ = w.finished(job: job, made(["a.jpg"]))
        w.take(["b.wav"])
        #expect(w.state == .ready(kind: .sound, files: ["b.wav"]))
    }

    @Test func clearPutsTheFilesAwayButNotWhileRunning() {
        var w = ConvertWork()
        w.take(["a.png"])
        w.take(["a.zip"])
        w.clear()
        #expect(w.state == .empty)
        #expect(w.trouble == nil)

        w.take(["a.png"])
        _ = w.start(.jpg)
        let running = w.state
        w.clear()
        #expect(w.state == running)
    }

    @Test func closingTheTabForgetsTheTroubleOnly() {
        var w = ConvertWork()
        w.take(["a.png"])
        w.take(["a.zip"])
        #expect(w.trouble != nil)
        w.forgetTrouble()
        #expect(w.trouble == nil)
        #expect(w.state == .ready(kind: .picture, files: ["a.png"]))
    }
}
