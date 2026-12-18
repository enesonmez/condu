// Taking a screenshot (`System/Capture.swift`). The real tool is never
// started here: `MacScreen` stands behind a `ScriptedRunner`, whose
// stand-in "tool" leaves a file or doesn't. The real `request()` is never
// called either, because it would bring up macOS' question on the test Mac.

import AppKit
import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct TakingAScreenshot {
    let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-shot-\(UUID().uuidString.prefix(8))")
    var file: URL { folder.appendingPathComponent("shot.png") }

    func made(_ tool: ((String) -> RunResult?)? = nil) -> (MacScreen, ScriptedRunner) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let runner = ScriptedRunner()
        if let tool = tool { runner.answer = { _, arguments, _, _ in tool(arguments.last ?? "") } }
        return (MacScreen(runner: runner), runner)
    }

    /// A tool that leaves `bytes` in the file it was given and works.
    func leaving(_ bytes: Int) -> (String) -> RunResult? {
        { path in
            FileManager.default.createFile(atPath: path, contents: Data(count: bytes))
            return RunResult()
        }
    }

    @Test func theToolIsToldExactlyWhatToDo() throws {
        let (screen, runner) = made(leaving(10))
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = screen.capture(.area, display: 1, sound: true, to: file)
        _ = screen.capture(.area, display: 1, sound: false, to: file)
        _ = screen.capture(.screen, display: 2, sound: true, to: file)
        _ = screen.capture(.screen, display: 1, sound: false, to: file)
        #expect(runner.ran.map(\.arguments) == [
            ["-i", "-t", "png", file.path],
            ["-x", "-i", "-t", "png", file.path],
            ["-D2", "-t", "png", file.path],
            ["-x", "-D1", "-t", "png", file.path],
        ])
        #expect(runner.ran.allSatisfy { $0.tool == .screencapture && $0.folder.path == folder.path })
    }

    @Test func aPictureCountsOnlyWhenTheFileIsReallyThere() {
        let (screen, _) = made(leaving(10))
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .taken)
        try? FileManager.default.removeItem(at: file)
        #expect(screen.capture(.area, display: 1, sound: false, to: file) == .taken)
    }

    @Test func anEmptyFileIsNoPicture() {
        let (screen, _) = made(leaving(0))
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .failed)
        #expect(screen.capture(.area, display: 1, sound: false, to: file) == .failed)
    }

    @Test func leavingThePickerWithoutPickingIsCancelledNotFailed() {
        let (screen, _) = made { _ in RunResult(end: .exited, status: 1) }
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(screen.capture(.area, display: 1, sound: false, to: file) == .cancelled)
        let (quiet, _) = made { _ in RunResult() }
        #expect(quiet.capture(.area, display: 1, sound: false, to: file) == .cancelled)
    }

    @Test func aWholeScreenWithNoFileFailed() {
        let (screen, _) = made { _ in RunResult(end: .exited, status: 1) }
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .failed)
        let (quiet, _) = made { _ in RunResult() }
        #expect(quiet.capture(.screen, display: 1, sound: false, to: file) == .failed)
    }

    @Test func aToolThatFailedLeavesNoPictureEvenIfAFileIsThere() {
        let (screen, _) = made { path in
            FileManager.default.createFile(atPath: path, contents: Data(count: 10))
            return RunResult(end: .exited, status: 1)
        }
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .failed)
    }

    @Test func aTimeoutOrAStoppedRunFails() {
        defer { try? FileManager.default.removeItem(at: folder) }
        for end in [RunResult.End.timedOut, .stopped] {
            let (screen, _) = made { _ in RunResult(end: end, status: 15) }
            #expect(screen.capture(.area, display: 1, sound: false, to: file) == .failed)
            #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .failed)
        }
        let (nothing, _) = made { _ in nil }
        #expect(nothing.capture(.area, display: 1, sound: false, to: file) == .failed)
    }

    @Test func withoutTheToolNothingRunsAndItFails() {
        let (screen, runner) = made(leaving(10))
        defer { try? FileManager.default.removeItem(at: folder) }
        runner.tools = []
        #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .failed)
        #expect(runner.ran.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func lookingAtThePermissionNeverMeansMacOSWasAsked() {
        let (screen, runner) = made()
        defer { try? FileManager.default.removeItem(at: folder) }
        // Without a call of `request` the answer is never "refused": nobody has been asked in this run.
        #expect(screen.permission == .allowed || screen.permission == .unasked)
        #expect(screen.permission == screen.permission)
        // Nor does taking a picture ask: no look at the permission and no request.
        _ = screen.capture(.screen, display: 1, sound: false, to: file)
        #expect(screen.permission == .allowed || screen.permission == .unasked)
        #expect(runner.ran.count == 1)
    }

    @Test func theScreenIsKeptAsServiceOnTheTool() {
        let services = Services()
        let runner = ScriptedRunner()
        services.slots["runner"] = runner as Runner
        #expect(services.screen is MacScreen)
        #expect(services.screen === services.screen)
    }
}

@Suite struct TheMadeUpScreen {
    let host = FakeHost()
    var file: URL { host.gate.tempDir.appendingPathComponent("shots/one.png") }

    @Test func aTakenPictureIsARealPictureOfSeveralColours() throws {
        let screen = ScriptedScreen(gate: host.gate)
        #expect(screen.capture(.screen, display: 1, sound: false, to: file) == .taken)
        let image = try #require(NSBitmapImageRep(data: try Data(contentsOf: file)))
        #expect(image.pixelsWide == 320 && image.pixelsHigh == 200)
        var colours = Set<String>()
        for (x, y) in [(5, 5), (60, 60), (200, 60), (60, 150), (250, 150), (300, 190)] {
            let c = try #require(image.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB))
            colours.insert(String(format: "%.1f %.1f %.1f", c.redComponent, c.greenComponent, c.blueComponent))
        }
        #expect(colours.count > 3)
    }

    @Test func otherResultsWriteNothing() {
        let screen = ScriptedScreen(gate: host.gate)
        for result in [ShotResult.cancelled, .failed] {
            screen.result = result
            #expect(screen.capture(.area, display: 1, sound: true, to: file) == result)
            #expect(!FileManager.default.fileExists(atPath: file.path))
        }
    }

    @Test func whatWasAskedIsNotedInOrder() {
        let screen = ScriptedScreen(gate: host.gate)
        _ = screen.capture(.area, display: 1, sound: true, to: file)
        _ = screen.capture(.screen, display: 2, sound: false, to: file)
        _ = screen.capture(.area, display: 1, sound: false, to: file)
        #expect(screen.captures == ["area", "screen 2 quiet", "area quiet"])
    }

    @Test func askingMovesThePermissionToWhatMacOSAnswersAndIsCounted() {
        let screen = ScriptedScreen(gate: host.gate)
        #expect(screen.permission == .allowed && screen.questions == 0)
        screen.permissionNow = .unasked
        screen.answer = .allowed
        screen.request()
        #expect(screen.permission == .allowed && screen.questions == 1)
        screen.permissionNow = .unasked
        screen.answer = .refused
        screen.request()
        #expect(screen.permission == .refused && screen.questions == 2)
    }

    @Test func theHookRunsBeforeThePictureIsThere() {
        let screen = ScriptedScreen(gate: host.gate)
        var there: Bool?
        let target = file
        screen.during = { there = FileManager.default.fileExists(atPath: target.path) }
        _ = screen.capture(.screen, display: 1, sound: true, to: file)
        #expect(there == false)
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}
