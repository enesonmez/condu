// The one door programs are started through (`System/Run.swift`). The real
// door is tried here with harmless programs of the system standing in for
// the two on its list: no screenshot is taken and LibreOffice isn't started.

import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct TheOnlyDoorForPrograms {
    /// A runner whose "screenshot tool" is `program`, and a folder of its own to run in.
    func made(_ program: String) -> (MacRunner, URL) {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-run-\(UUID().uuidString.prefix(8))")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (MacRunner(paths: [.screencapture: program]), folder)
    }

    @Test func theListIsThreeProgramsAtFixedPlaces() {
        #expect(RunTool.allCases.map(\.path) == ["/usr/sbin/screencapture", "/Applications/LibreOffice.app/Contents/MacOS/soffice", "/usr/bin/ditto"])
        // On this Mac: macOS' tool is there; LibreOffice is whatever it is (only looked at, never started).
        let real = MacRunner()
        #expect(real.has(.screencapture) && real.has(.ditto))
        #expect(real.has(.soffice) == FileManager.default.isExecutableFile(atPath: RunTool.soffice.path))
    }

    @Test func aProgramIsStartedWithItsArgumentsAsTheyAre() throws {
        let (runner, folder) = made("/bin/echo")
        defer { try? FileManager.default.removeItem(at: folder) }
        // No shell reads this: what looks like commands stays words, and no file appears.
        let nasty = ["$(touch made-by-a-shell)", "`touch made-by-a-shell`", "; touch made-by-a-shell", "a b", "*"]
        let result = try #require(runner.run(.screencapture, nasty, in: folder, timeout: 5, stop: nil))
        #expect(result.worked && result.end == .exited)
        #expect(result.output == nasty.joined(separator: " ") + "\n")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func itRunsInTheFolderItWasGivenAndSaysHowItEnded() throws {
        let (pwd, folder) = made("/bin/pwd")
        defer { try? FileManager.default.removeItem(at: folder) }
        let where_ = try #require(pwd.run(.screencapture, [], in: folder, timeout: 5, stop: nil))
        #expect(URL(fileURLWithPath: where_.output.trimmingCharacters(in: .newlines)).resolvingSymlinksInPath().path
            == folder.resolvingSymlinksInPath().path)
        let (failing, _) = made("/usr/bin/false")
        let failed = try #require(failing.run(.screencapture, [], in: folder, timeout: 5, stop: nil))
        #expect(!failed.worked && failed.end == .exited && failed.status == 1)
    }

    @Test func whatAQuickProgramSaysLastIsNotLost() throws {
        let (echo, folder) = made("/bin/echo")
        defer { try? FileManager.default.removeItem(at: folder) }
        let said = (0..<150).map { echo.run(.screencapture, ["\($0)"], in: folder, timeout: 5, stop: nil)?.output }
        #expect(said == (0..<150).map { "\($0)\n" })
    }

    @Test func itGetsASmallEnvironmentOfItsOwn() throws {
        setenv("CONDU_TEST_SECRET", "not for others", 1)
        defer { unsetenv("CONDU_TEST_SECRET") }
        let (runner, folder) = made("/usr/bin/env")
        defer { try? FileManager.default.removeItem(at: folder) }
        let result = try #require(runner.run(.screencapture, [], in: folder, timeout: 5, stop: nil))
        let names = Set(result.output.split(separator: "\n").compactMap { $0.split(separator: "=").first.map(String.init) })
        #expect(!result.output.contains("CONDU_TEST_SECRET") && !result.output.contains("not for others"))
        // (macOS adds one of its own about text.)
        #expect(names.subtracting(["__CF_USER_TEXT_ENCODING"]) == ["PATH", "HOME", "TMPDIR", "USER", "LOGNAME", "LANG"])
        #expect(result.output.contains("PATH=/usr/bin:/bin:/usr/sbin:/sbin\n"))
    }

    @Test func oneThatTakesTooLongIsEnded() throws {
        let (runner, folder) = made("/bin/sleep")
        defer { try? FileManager.default.removeItem(at: folder) }
        let began = Date()
        let result = try #require(runner.run(.screencapture, ["30"], in: folder, timeout: 0.3, stop: nil))
        #expect(result.end == .timedOut && !result.worked)
        #expect(Date().timeIntervalSince(began) < 3)
    }

    /// Asked to end it goes on. Waited for without end, the converter would stand still for good.
    @Test func oneThatDoesNotListenIsEndedAllTheSame() throws {
        let (runner, folder) = made("/bin/sh")
        defer { try? FileManager.default.removeItem(at: folder) }
        let began = Date()
        let deaf = ["-c", "trap '' TERM; while :; do sleep 0.2; done"]
        let result = try #require(runner.run(.screencapture, deaf, in: folder, timeout: 0.3, stop: nil))
        #expect(result.end == .timedOut && result.status == SIGKILL)
        #expect((MacRunner.grace...MacRunner.grace + 4).contains(Date().timeIntervalSince(began)), "it was given its moment to end by itself")
    }

    @Test func theUsersStopEndsIt() throws {
        let (runner, folder) = made("/bin/sleep")
        defer { try? FileManager.default.removeItem(at: folder) }
        let stop = StopFlag()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) { stop.set() }
        let began = Date()
        let result = try #require(runner.run(.screencapture, ["30"], in: folder, timeout: 20, stop: stop))
        #expect(result.end == .stopped && Date().timeIntervalSince(began) < 3)
    }

    @Test func aTalkativeProgramNeitherWaitsNorFillsTheMemory() throws {
        let (runner, folder) = made("/usr/bin/yes")
        defer { try? FileManager.default.removeItem(at: folder) }
        let result = try #require(runner.run(.screencapture, [], in: folder, timeout: 0.4, stop: nil))
        #expect(result.end == .timedOut)
        #expect(result.output.utf8.count == MacRunner.mostOutput)
    }

    @MainActor @Test func nothingIsStartedOnTheMainThread() {
        let (runner, folder) = made("/bin/echo")
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(Thread.isMainThread)
        #expect(runner.run(.screencapture, ["x"], in: folder, timeout: 5, stop: nil) == nil)
    }

    @Test func onlyARealProgramNobodyElseCanChangeIsStarted() throws {
        let fm = FileManager.default
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath().appendingPathComponent("condu-run-\(UUID().uuidString.prefix(8))")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: folder) }
        #expect(MacRunner.runnable("/bin/echo") != nil)
        #expect(MacRunner.runnable(nil) == nil && MacRunner.runnable("echo") == nil && MacRunner.runnable("/bin") == nil)
        #expect(MacRunner.runnable("/nowhere/at/all") == nil)
        // A link to a program is not that program's place.
        let link = folder.appendingPathComponent("link")
        try fm.createSymbolicLink(atPath: link.path, withDestinationPath: "/bin/echo")
        #expect(MacRunner.runnable(link.path) == nil)
        // A copy others may write to could be anything by now; one only its owner can change is fine.
        let copy = folder.appendingPathComponent("copy")
        try fm.copyItem(atPath: "/bin/echo", toPath: copy.path)
        try fm.setAttributes([.posixPermissions: 0o777], ofItemAtPath: copy.path)
        #expect(MacRunner.runnable(copy.path) == nil)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: copy.path)
        #expect(MacRunner.runnable(copy.path) != nil)
        try fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: copy.path)
        #expect(MacRunner.runnable(copy.path) == nil, "not a program")
        // And a runner whose program isn't there starts nothing.
        let (missing, _) = made("/nowhere/at/all")
        #expect(!missing.has(.screencapture))
        #expect(missing.run(.screencapture, [], in: folder, timeout: 1, stop: nil) == nil)
        #expect(missing.run(.soffice, [], in: folder, timeout: 1, stop: nil) == nil, "a program that isn't on its list")
    }

    @Test func theStandInStartsNothingAndRemembersWhatWasAsked() throws {
        let runner = ScriptedRunner()
        let folder = URL(fileURLWithPath: "/nowhere")
        #expect(runner.has(.screencapture) && !runner.has(.soffice))
        #expect(runner.run(.soffice, ["--headless"], in: folder, timeout: 1, stop: nil) == nil)
        #expect(runner.run(.screencapture, ["-i", "a.png"], in: folder, timeout: 1, stop: nil)?.worked == true)
        runner.answer = { _, _, _, _ in RunResult(end: .exited, status: 1) }
        #expect(runner.run(.screencapture, [], in: folder, timeout: 1, stop: nil)?.worked == false)
        #expect(runner.ran.map(\.arguments) == [["-i", "a.png"], []])
    }
}
