// The Tools tab drawn without a window, and what its buttons do, with
// scripted stand-ins for macOS: the screen (`ScriptedScreen`), the file
// window (`ScriptedPicker`) and the converter (`ScriptedConverter`, or a
// held one here). No picture of the real screen is taken, no window opens,
// no file is converted for real, and nothing is written outside the test's
// own folder.

import AppKit
import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

/// A converter that notes the stop flag it was given and says how far it got.
private final class HeldConverter: Converter {
    var hasOffice = false
    private(set) var stops: [StopFlag] = []

    func convert(_ files: [String], kind: FileKind, to: ConvertTo, into folder: URL?, stop: StopFlag,
                 progress: @escaping (Double) -> Void) -> ConvertOutcome {
        stops.append(stop)
        progress(0.42)
        if stop.isSet { return ConvertOutcome(stopped: true) }
        return ConvertOutcome(made: files.map { ($0 as NSString).deletingPathExtension + "." + to.ending })
    }
}

private struct Tab {
    let host: FakeHost
    let panel: ToolsPanel
    let board: FakeBoard

    init(_ config: String = "") {
        host = FakeHost(config: config)
        // The test's own clipboard: the user's is never touched.
        board = host.fakeBoard()
        panel = ToolsPanel(host: host)
    }

    var screen: ScriptedScreen { host.services.screen as! ScriptedScreen }
    var picker: ScriptedPicker { host.services.picker as! ScriptedPicker }
    var converter: ScriptedConverter { host.services.converter(host.gate) as! ScriptedConverter }
    var state: [String: Any] { panel.debugState() }
    var files: URL { host.root.appendingPathComponent("files") }
    /// Where a test's Condu keeps screenshots: in its own data folder.
    var shots: URL { host.gate.dataDir.appendingPathComponent("screenshots") }

    func file(_ name: String) -> String { files.appendingPathComponent(name).path }

    func shotNames() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: shots.path)) ?? []).sorted()
    }

    /// Draws at the usual width and the narrowest; the painter of the usual one.
    @discardableResult
    func draw(_ name: String, sourceLocation: SourceLocation = #_sourceLocation) -> Painter? {
        Draw.panel(panel, "tools/\(name)-narrow", w: Draw.narrow.w, sourceLocation: sourceLocation)
        return Draw.panel(panel, "tools/\(name)", sourceLocation: sourceLocation)
    }

    /// Two made-up screenshots in the folder.
    func twoShots() {
        let png = ScriptedScreen.picture()!
        try? host.gate.write(png, to: shots.appendingPathComponent("Screenshot 2026-12-07 at 09.12.40.png"))
        try? host.gate.write(png, to: shots.appendingPathComponent("Screenshot 2026-12-07 at 11.30.05.png"))
    }

    func click(_ painter: Painter?, _ action: String) -> Bool {
        Draw.click(panel, painter, action)
    }
}

private let longPicture = "The harbour at dusk, seen from the old lighthouse, take2.jpg"
private let longFilm = "Our trip along the coast, first day, filmed from the boat.mov"
private let longSheet = "Quarterly figures for the north and south shops, final1.xlsx"

@Suite(.serialized) struct ToolsTabPictures {
    @Test func theNamesAreLong() {
        #expect([longPicture, longFilm, longSheet].allSatisfy { $0.count >= 60 })
    }

    @Test func emptyAndWithTheLastScreenshots() {
        let t = Tab()
        t.panel.opened()
        t.draw("empty")
        #expect(t.state["shots"] as? Int == 0)
        t.twoShots()
        t.panel.opened()
        #expect(t.state["shots"] as? Int == 2)
        let p = t.draw("shots")
        // The newest first, and each can be opened and dragged out.
        #expect(t.click(p, "tools.shot:0"))
        #expect(t.host.opened.last?.lastPathComponent == "Screenshot 2026-12-07 at 11.30.05.png")
        let items = t.panel.dragItems(Action("tools.shot", "1"))
        #expect((items.first as? NSURL)?.lastPathComponent == "Screenshot 2026-12-07 at 09.12.40.png")
        #expect(p?.hits.regions.first { $0.action == Action("tools.shot", "0") }?.draggable == true)
        // Closed, they are let go.
        t.panel.closed()
        #expect(t.state["shots"] as? Int == 0)
    }

    @Test func readyWithPictures() {
        let t = Tab()
        t.twoShots()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file(longPicture)), URL(fileURLWithPath: t.file("harbour.png"))])
        #expect(t.state["offers"] as? [String] == ["PNG", "JPG", "HEIC", "PDF", "TIFF", "BMP"])
        let p = t.draw("ready")
        for to in ["png", "jpg", "heic", "pdf", "tiff", "bmp"] {
            #expect(p?.hits.region(for: Action("tools.to", to)) != nil, "\(to) can be pressed")
        }
        t.panel.dropped([URL(fileURLWithPath: t.file(longPicture))])
        t.draw("ready-one")
    }

    @Test func readyWithAFilmMP3IsShownButCantBePressed() {
        let t = Tab()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file(longFilm))])
        let p = t.draw("ready-film")
        #expect(p?.hits.region(for: Action("tools.to", "mp4")) != nil)
        #expect(!t.click(p, "tools.to:mp3"))
        #expect(t.converter.asked.isEmpty)
        #expect(t.state["state"] as? String == "ready")
    }

    @Test func aSheetWithoutLibreOfficeOffersOnlyToGetIt() {
        let t = Tab()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file(longSheet))])
        let p = t.draw("ready-sheet")
        #expect(!(p?.hits.regions.contains { $0.action.id == "tools.to" } ?? true))
        #expect(t.click(p, "tools.office"))
        #expect(t.host.opened == [URL(string: "https://www.libreoffice.org/download/")!])
        // Installed meanwhile: the tab sees it the next time it opens, and offers the sheet's own chips.
        t.converter.office = true
        t.panel.closed()
        t.panel.opened()
        let q = t.draw("ready-sheet-office")
        #expect(q?.hits.region(for: Action("tools.to", "pdf")) != nil)
        #expect(q?.hits.region(for: Action("tools.office")) == nil)
    }

    @Test func runningAt42PercentAndDone() {
        let t = Tab()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file(longPicture))])
        let scripted = t.converter
        scripted.parts = [0.2, 0.42]
        var seen: [String: Any] = [:]
        scripted.outcome = { files, _, to, _ in
            // Drawn while the job is still running, as far as it said it got.
            seen = t.state
            t.draw("running")
            return ConvertOutcome(made: files.map { ($0 as NSString).deletingPathExtension + "." + to.ending })
        }
        let p = t.draw("before-running")
        #expect(t.click(p, "tools.to:png"))
        #expect(seen["state"] as? String == "running" && seen["part"] as? Double == 0.42 && seen["to"] as? String == "PNG")
        #expect(t.state["state"] as? String == "done")
        t.draw("done")
        #expect(t.host.popups.last?.title == "Converted")
    }

    @Test func doneWithFailures() {
        let t = Tab()
        t.panel.opened()
        let names = [longPicture, "harbour.png", "broken.heic", "lighthouse.webp"]
        t.panel.dropped(names.map { URL(fileURLWithPath: t.file($0)) })
        t.converter.outcome = { files, _, _, _ in
            ConvertOutcome(made: [files[0] + ".jpg", files[1] + ".jpg"], failed: [files[2], files[3]], why: Tools.Why.unreadablePicture)
        }
        let p = t.draw("ready-four")
        #expect(t.click(p, "tools.to:jpg"))
        #expect(t.state["state"] as? String == "done" && t.state["failed"] as? Int == 2)
        t.draw("done-failures")
        #expect(t.host.popups.last?.title == "Not all converted")
    }

    @Test func troubleAndAnotherFolder() {
        let t = Tab()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file(longPicture))])
        t.converter.outcome = { files, _, _, folder in
            folder == nil ? ConvertOutcome(failed: files, why: Tools.Why.cantWriteFolder, needsFolder: true) : ConvertOutcome(made: [folder!.path + "/x.jpg"])
        }
        let p = t.draw("ready-before")
        #expect(t.click(p, "tools.to:png"))
        #expect(t.state["needsFolder"] as? Bool == true)
        #expect(t.state["trouble"] as? String == Tools.Why.cantWriteFolder)
        t.draw("ready-trouble")
        #expect(t.host.popups.last?.title == "Not converted" && t.host.popups.last?.body == Tools.Why.cantWriteFolder)
    }

    @Test func withoutTheScreenRecordingPermission() {
        let t = Tab()
        t.screen.permissionNow = .unasked
        t.panel.opened()
        let p = t.draw("empty-again")
        #expect(t.click(p, "tools.area"))
        #expect(t.state["note"] as? Bool == true)
        t.draw("permission")
    }

    @Test func inTurkishTheWordsFitToo() {
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        defer { I18n.shared.use(.en, folder: AppResources.url("lang")) }
        let t = Tab()
        t.twoShots()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file(longFilm))])
        t.draw("ready-tr")
        let u = Tab()
        u.screen.permissionNow = .unasked
        u.panel.opened()
        u.panel.dropped([URL(fileURLWithPath: u.file(longSheet))])
        _ = u.click(Draw.panel(u.panel, "tools/scratch-tr"), "tools.area")
        u.draw("permission-tr")
    }
}

@Suite(.serialized) struct ToolsTabScreenshots {
    @Test func openingTheTabAsksMacOSNothing() {
        let t = Tab()
        t.screen.permissionNow = .unasked
        t.panel.opened()
        t.draw("scratch")
        _ = t.panel.debugState()
        t.panel.closed()
        t.panel.opened()
        #expect(t.screen.questions == 0)
        #expect(t.screen.captures.isEmpty)
        #expect(t.host.hides.isEmpty)
    }

    @Test func withoutThePermissionAClickAsksOnceTakesNothingAndSaysHowToAllowIt() {
        let t = Tab()
        t.screen.permissionNow = .unasked
        t.screen.answer = .refused
        t.panel.opened()
        var p = t.draw("scratch")
        #expect(t.click(p, "tools.area"))
        #expect(t.screen.questions == 1)
        #expect(t.screen.captures.isEmpty && t.host.hides.isEmpty && t.host.popups.isEmpty)
        #expect(t.shotNames().isEmpty)
        #expect(t.state["note"] as? Bool == true)
        p = t.draw("scratch")
        #expect(t.click(p, "tools.allow"))
        #expect(t.host.opened.map(\.absoluteString) == [SystemSettings.Page.screenRecording.rawValue])
        // The note stays while a look finds no permission, and goes once it is given.
        t.panel.closed()
        t.panel.opened()
        #expect(t.state["note"] as? Bool == true)
        t.screen.permissionNow = .allowed
        t.panel.closed()
        t.panel.opened()
        #expect(t.state["note"] as? Bool == false)
        #expect(t.screen.questions == 1)
    }

    @Test func macOSsYesAtTheQuestionTakesThePictureAtOnce() {
        let t = Tab()
        t.screen.permissionNow = .unasked
        t.screen.answer = .allowed
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.screen"))
        #expect(t.screen.questions == 1 && t.screen.captures.count == 1)
        #expect(t.shotNames().count == 1)
    }

    @Test func theKeyWithoutThePermissionOpensTheTabSoTheNoteIsSeen() {
        let t = Tab()
        t.screen.permissionNow = .unasked
        t.panel.shoot(.area)
        #expect(t.host.switched == [.tools])
        #expect(t.screen.questions == 1 && t.screen.captures.isEmpty)
        // On view, the key changes nothing but the note.
        t.panel.opened()
        t.panel.shoot(.area)
        #expect(t.host.switched == [.tools])
    }

    @Test func aScreenshotGoesIntoTheTestsOwnFolderIsCopiedAndNothingIsOverwritten() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let t = Tab()
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.screen"))
        #expect(t.screen.captures == ["screen 1"])
        #expect(t.shotNames() == ["Screenshot 2026-12-07 at 14.05.00.png"])
        let first = t.shots.appendingPathComponent(t.shotNames()[0])
        #expect(FileGate.resolved(first).path.hasPrefix(FileGate.resolved(t.host.root).path), "never the user's own Pictures")
        let bytes = try Data(contentsOf: first)
        #expect(t.board.content?.png == bytes)
        #expect(t.host.popups.last?.title == "Screenshot taken" && t.host.popups.last?.body == first.lastPathComponent)
        #expect(t.state["shots"] as? Int == 1)
        // Another in the same second gets a name of its own.
        t.host.isOpen = true
        #expect(t.click(t.draw("scratch"), "tools.screen"))
        #expect(t.shotNames() == ["Screenshot 2026-12-07 at 14.05.00 2.png", "Screenshot 2026-12-07 at 14.05.00.png"])
        #expect(try Data(contentsOf: first) == bytes)
        // The work folders are gone.
        #expect(((try? FileManager.default.contentsOfDirectory(atPath: t.host.gate.tempDir.path)) ?? []).isEmpty)
    }

    @Test func theIslandIsOutOfThePictureAndComesBackHoweverItEnds() {
        for result in [ShotResult.taken, .cancelled, .failed] {
            let t = Tab()
            t.screen.result = result
            var during: [Bool] = []
            t.screen.during = { [host = t.host] in during = host.hides }
            t.panel.opened()
            #expect(t.click(t.draw("scratch"), "tools.area"))
            #expect(during == [true] && t.host.hides == [true, false], "\(result)")
        }
    }

    @Test func theIslandComesBackThoughTheTabWasSwitchedOffMeanwhile() {
        let host = FakeHost()
        _ = host.fakeBoard()
        let held = HeldWork(host)
        var panel: ToolsPanel? = ToolsPanel(host: host)
        panel?.shoot(.screen)
        #expect(host.hides == [true])
        panel = nil
        held.release()
        #expect(host.hides == [true, false])
    }

    @Test func withoutCopyAndSoundNeitherHappens() {
        let t = Tab("[screenshots]\ncopy = false\nsound = false\n")
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.screen"))
        #expect(t.screen.captures == ["screen 1 quiet"])
        #expect(t.shotNames().count == 1)
        #expect(t.board.content == nil && t.board.changeCount == 0)
    }

    @Test func theFolderOfTheSettingsIsUsed() {
        let t = Tab("[screenshots]\nfolder = \"~/Shots\"\n")
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.area"))
        let folder = t.host.gate.home.appendingPathComponent("Shots")
        #expect(((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).count == 1)
        // The folder button shows it.
        #expect(t.click(t.draw("scratch"), "tools.folder"))
        #expect(t.host.opened.last?.path == folder.path)
    }

    @Test func theFolderButtonShowsTheFolderAboveWhileThereIsNoFolderYet() {
        let t = Tab()
        t.host.fakeSources().gone = [t.host.gate.dataDir.appendingPathComponent("screenshots").path]
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.folder"))
        #expect(t.host.opened.map(\.path) == [t.host.gate.dataDir.path])
        #expect(t.shotNames().isEmpty, "showing it makes nothing")
    }

    @Test func aCancelledPickLeavesNothingAndSaysNothing() {
        let t = Tab()
        t.screen.result = .cancelled
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.area"))
        #expect(t.screen.captures == ["area"])
        #expect(t.host.popups.isEmpty && t.shotNames().isEmpty && t.board.content == nil)
        #expect(((try? FileManager.default.contentsOfDirectory(atPath: t.host.gate.tempDir.path)) ?? []).isEmpty)
        #expect(t.state["shooting"] as? Bool == false)
    }

    @Test func aFailedOneSaysSo() {
        let t = Tab()
        t.screen.result = .failed
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.area"))
        #expect(t.host.popups.map(\.title) == ["No screenshot"])
        #expect(t.host.popups.first?.body == "macOS' screenshot tool didn't answer")
        #expect(t.shotNames().isEmpty)
    }

    @Test func aFolderThatCantBeWrittenToIsSaid() {
        let t = Tab("[screenshots]\nfolder = \"/System/Condu\"\n")
        t.panel.opened()
        #expect(t.click(t.draw("scratch"), "tools.screen"))
        #expect(t.host.popups.map(\.title) == ["No screenshot"])
        #expect(t.host.popups.first?.body == "The screenshots folder can't be written to")
        #expect(!FileManager.default.fileExists(atPath: "/System/Condu"))
    }

    @Test func oneScreenshotAtATime() {
        let t = Tab()
        t.panel.opened()
        t.screen.during = { [panel = t.panel] in panel.shoot(.area) }
        #expect(t.click(t.draw("scratch"), "tools.screen"))
        #expect(t.screen.captures == ["screen 1"])
        #expect(t.shotNames().count == 1)
    }
}

@Suite(.serialized) struct ToolsTabConverter {
    @Test func filesAreTakenOnlyWhenTheyCanBeConverted() {
        let t = Tab()
        let png = URL(fileURLWithPath: t.file("holiday.png")), notes = URL(fileURLWithPath: t.file("notes.md"))
        // Closed too: the island has closed by the time a file comes from Finder, and it asks only the tab in front.
        #expect(t.panel.accepts([png]))
        t.panel.opened()
        #expect(t.panel.accepts([notes, png]))
        #expect(!t.panel.accepts([notes]))
        #expect(!t.panel.accepts([URL(string: "https://example.com/a.png")!]))
        t.panel.dropped([notes])
        #expect(t.state["state"] as? String == "empty" && t.state["trouble"] as? String == "That kind of file can't be converted")
        t.draw("empty-trouble")
        // Closing forgets what went wrong.
        t.panel.closed()
        #expect(t.state["trouble"] == nil)
    }

    @Test func droppedConvertedAndShown() {
        let t = Tab()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file("holiday.png"))])
        #expect(t.state["state"] as? String == "ready" && t.state["kind"] as? String == "picture" && t.state["files"] as? Int == 1)
        #expect(t.state["offers"] as? [String] == ["JPG", "HEIC", "PDF", "TIFF", "BMP"])
        #expect(t.click(t.draw("scratch"), "tools.to:jpg"))
        let asked = t.converter.asked
        #expect(asked.count == 1)
        #expect(asked.first?.files == [t.file("holiday.png")] && asked.first?.kind == .picture && asked.first?.to == .jpg && asked.first?.folder == nil)
        #expect(t.state["state"] as? String == "done" && t.state["madeNames"] as? [String] == ["holiday.jpg"])
        #expect(t.click(t.draw("scratch"), "tools.show"))
        #expect(t.host.revealed.map(\.path) == [t.file("holiday.jpg")])
        // The × puts them away.
        #expect(t.click(t.draw("scratch"), "tools.clear"))
        #expect(t.state["state"] as? String == "empty")
    }

    @Test func chosenInMacOSsWindow() {
        let t = Tab()
        t.panel.opened()
        t.picker.files = [URL(fileURLWithPath: t.file("a.mp3")), URL(fileURLWithPath: t.file("b.wav"))]
        #expect(t.click(t.draw("scratch"), "tools.choose"))
        #expect(t.picker.asked == ["files \(Tools.endings.count)"])
        #expect(t.state["kind"] as? String == "sound" && t.state["files"] as? Int == 2)
        // Leaving the window changes nothing.
        #expect(t.click(t.draw("scratch"), "tools.clear"))
        #expect(t.click(t.draw("scratch"), "tools.choose"))
        #expect(t.state["state"] as? String == "empty" && t.state["trouble"] == nil)
        // "More files" after a job asks again.
        t.picker.files = [URL(fileURLWithPath: t.file("c.wav"))]
        #expect(t.click(t.draw("scratch"), "tools.choose"))
        #expect(t.click(t.draw("scratch"), "tools.to:m4a"))
        t.picker.files = [URL(fileURLWithPath: t.file("d.png"))]
        #expect(t.click(t.draw("scratch"), "tools.choose"))
        #expect(t.state["kind"] as? String == "picture")
    }

    @Test func cancelSetsTheStopFlagAndAStoppedJobSaysNothing() {
        let t = Tab()
        let held = HeldWork(t.host), conv = HeldConverter()
        t.host.services.slots["converter"] = conv as Converter
        t.panel.opened()
        held.release()
        t.panel.dropped([URL(fileURLWithPath: t.file("holiday.png"))])
        #expect(t.click(t.draw("scratch"), "tools.to:jpg"))
        #expect(t.state["state"] as? String == "running")
        // Files dropped meanwhile wait: the running job keeps its own.
        t.panel.dropped([URL(fileURLWithPath: t.file("other.png"))])
        #expect(t.state["trouble"] as? String == "Wait for this one first" && t.state["files"] as? Int == 1)
        t.draw("running-wait")
        let p = t.draw("scratch")
        #expect(p?.hits.region(for: Action("tools.clear")) == nil, "nothing to put away while it runs")
        #expect(t.click(p, "tools.cancel"))
        held.release()
        #expect(conv.stops.count == 1 && conv.stops[0].isSet)
        #expect(t.state["state"] as? String == "ready" && t.host.popups.isEmpty)
    }

    @Test func stoppingTheAppStopsARunningJob() {
        let t = Tab()
        let held = HeldWork(t.host), conv = HeldConverter()
        t.host.services.slots["converter"] = conv as Converter
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file("clip.mov"))])
        #expect(t.click(t.draw("scratch"), "tools.to:mp4"))
        // It goes on while the island is closed.
        t.panel.closed()
        #expect(t.state["state"] as? String == "running")
        t.panel.stop()
        held.release()
        #expect(conv.stops.first?.isSet == true)
    }

    @Test func aJobThatEndsWhileTheTabIsClosedIsSaidLater() {
        let t = Tab()
        let held = HeldWork(t.host)
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file("holiday.png"))])
        #expect(t.click(t.draw("scratch"), "tools.to:jpg"))
        t.panel.closed()
        held.release()
        #expect(t.host.popups.last?.title == "Converted" && t.host.popups.last?.canWait == true)
        #expect(t.state["state"] as? String == "done")
    }

    @Test func aFolderThatCantBeWrittenToLetsTheUserChooseAnother() {
        let t = Tab()
        t.panel.opened()
        t.panel.dropped([URL(fileURLWithPath: t.file("holiday.png"))])
        t.converter.outcome = { files, _, to, folder in
            guard let folder = folder else { return ConvertOutcome(failed: files, why: Tools.Why.cantWriteFolder, needsFolder: true) }
            return ConvertOutcome(made: [folder.appendingPathComponent("holiday." + to.ending).path])
        }
        #expect(t.click(t.draw("scratch"), "tools.to:jpg"))
        var p = t.draw("scratch")
        #expect(p?.hits.region(for: Action("tools.where")) != nil)
        // Leaving macOS' window chooses nothing.
        #expect(t.click(p, "tools.where"))
        #expect(t.state["folderChosen"] as? Bool == false)
        let elsewhere = t.host.root.appendingPathComponent("elsewhere")
        t.picker.folder = elsewhere
        p = t.draw("scratch")
        #expect(t.click(p, "tools.where"))
        #expect(t.state["folderChosen"] as? Bool == true)
        t.draw("ready-folder")
        #expect(t.click(t.draw("scratch"), "tools.to:heic"))
        #expect(t.converter.asked.map(\.folder) == [nil, elsewhere])
        #expect(t.state["madeNames"] as? [String] == ["holiday.heic"])
        // New files forget it.
        t.panel.dropped([URL(fileURLWithPath: t.file("other.png"))])
        #expect(t.state["folderChosen"] as? Bool == false && t.state["needsFolder"] as? Bool == false)
    }
}
