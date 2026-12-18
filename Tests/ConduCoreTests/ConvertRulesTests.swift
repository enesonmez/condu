// The file converter's arithmetic and words (`ConvertRules.swift`): sizes
// of films, pages and pictures, the names of a result's parts, and the
// reasons it gives.

import Foundation
import Testing
@testable import ConduCore

@Suite struct ConvertRulesTests {
    @Test func aSmallerFilmHasItsShortSideAt720AndKeepsItsShape() {
        #expect(Tools.smallFilm(width: 1920, height: 1080) == (1280, 720))
        #expect(Tools.smallFilm(width: 3840, height: 2160) == (1280, 720))
        // Upright, the short side is the width.
        #expect(Tools.smallFilm(width: 1080, height: 1920) == (720, 1280))
        // A square, and a shape that doesn't divide evenly: both sides even, the shape near enough.
        #expect(Tools.smallFilm(width: 1000, height: 1000) == (720, 720))
        let odd = Tools.smallFilm(width: 1001, height: 1601)
        #expect(odd.width == 720 && odd.height % 2 == 0 && abs(Double(odd.height) / 720 - 1601.0 / 1001) < 0.01)
    }

    @Test func aFilmThatIsSmallAlreadyIsNeverBlownUp() {
        #expect(Tools.smallFilm(width: 640, height: 360) == (640, 360))
        #expect(Tools.smallFilm(width: 1280, height: 720) == (1280, 720))
        // Odd sides go down to even, never up.
        #expect(Tools.smallFilm(width: 641, height: 361) == (640, 360))
        #expect(Tools.smallFilm(width: 0, height: 0) == (2, 2))
    }

    @Test func aSmallerFilmGetsFewerBitsButNeverMoreThanItsSizeUsuallyNeeds() {
        let usual = Tools.usualFilmRate(width: 1280, height: 720)
        #expect(usual > 3_000_000 && usual < 5_000_000)
        // A quarter of the points, a quarter of the bits.
        #expect(Tools.smallFilmRate(8_000_000, from: (2560, 1440), to: (1280, 720)) == 2_000_000)
        // A film spending a lot gets no more than usual.
        #expect(Tools.smallFilmRate(80_000_000, from: (1920, 1080), to: (1280, 720)) == usual)
        // One that isn't made smaller spends no more than it did.
        #expect(Tools.smallFilmRate(1_000_000, from: (640, 360), to: (640, 360)) == 1_000_000)
        // Not known: the usual; next to nothing: a floor.
        #expect(Tools.smallFilmRate(0, from: (1920, 1080), to: (1280, 720)) == usual)
        #expect(Tools.smallFilmRate(.nan, from: (1920, 1080), to: (1280, 720)) == usual)
        #expect(Tools.smallFilmRate(10, from: (1920, 1080), to: (1280, 720)) == 100_000)
    }

    @Test func aPicturesPageHasItsShapeWithTheLongSideOfAnA4Sheet() {
        #expect(Tools.pageSize(pictureWidth: 4000, pictureHeight: 2000) == (842, 421))
        #expect(Tools.pageSize(pictureWidth: 100, pictureHeight: 200) == (421, 842))
        #expect(Tools.pageSize(pictureWidth: 10, pictureHeight: 10) == (842, 842))
        #expect(Tools.pageSize(pictureWidth: 0, pictureHeight: 0) == (842, 842))
    }

    @Test func aPageIsDrawnAt200DotsPerInchButPostersStayWithinBounds() {
        // A4 in points.
        #expect(Tools.pagePixels(width: 595.28, height: 841.89) == (1654, 2339))
        // Letter.
        #expect(Tools.pagePixels(width: 612, height: 792) == (1700, 2200))
        // A poster: the longest side is held at 6000, the shape kept.
        #expect(Tools.pagePixels(width: 7200, height: 3600) == (6000, 3000))
        #expect(Tools.pagePixels(width: 0, height: 0) == (1, 1))
        #expect(Tools.pagePixels(width: .infinity, height: -5) == (1, 1))
    }

    @Test func thePartsOfAResultAreNumberedSoThatTheySortInOrder() {
        #expect(Tools.partName("report", 1, of: 3) == "report 01")
        #expect(Tools.partName("report", 12, of: 12) == "report 12")
        #expect(Tools.partName("report", 7, of: 120) == "report 007")
        #expect(Tools.partName("report", 1, of: 1) == "report 01")
    }

    @Test func aSheetsNameIsMadeFitForAFile() {
        #expect(Tools.sheetFileName("prices", "May") == "prices - May")
        #expect(Tools.sheetFileName("prices", "Q1/Q2: totals") == "prices - Q1_Q2_ totals")
        #expect(Tools.sheetFileName("prices", "..hidden") == "prices - hidden")
        #expect(Tools.sheetFileName("prices", "  ") == nil)
    }

    @Test func everyReasonIsASentenceOfItsOwn() {
        let all = [
            Tools.Why.unreadablePicture, Tools.Why.unwritablePicture, Tools.Why.unreadable, Tools.Why.unreadablePDF,
            Tools.Why.locked, Tools.Why.noText, Tools.Why.noSound, Tools.Why.noMP3, Tools.Why.needsOffice,
            Tools.Why.officeFailed, Tools.Why.officeTooLong, Tools.Why.nothingCameOut, Tools.Why.cantWriteFolder,
            Tools.Why.noRoom, Tools.Why.noName, Tools.Why.notThatFormat, Tools.Why.failed,
        ]
        #expect(Set(all).count == all.count)
        #expect(all.allSatisfy { !$0.isEmpty && $0.first?.isUppercase == true || $0.hasPrefix("macOS") })
        #expect(Tools.Why.noMP3 == "macOS can't write MP3")
        #expect(Tools.Why.needsOffice == "Needs LibreOffice (free)")
    }
}
