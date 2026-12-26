// Saving on a disk that is full: a small disk image of the test's own, filled
// to the last byte. What was kept there before must still be there, whole.

import Foundation
import Testing
@testable import ConduCore

/// Starts one of macOS' own programs (the test does, never the app) and says whether it did its work.
private func hdiutil(_ args: [String]) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    p.waitUntilExit()
    return p.terminationStatus == 0
}

/// A disk of 4 MB, mounted in a folder of the test's own where no Finder window shows it.
private final class SmallDisk {
    let root = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath().appendingPathComponent("condu-disk-\(UUID().uuidString.prefix(8))")
    let volume: URL

    init?() {
        let fm = FileManager.default
        let image = root.appendingPathComponent("small.dmg"), mounts = root.appendingPathComponent("mounts")
        volume = mounts
        try? fm.createDirectory(at: mounts, withIntermediateDirectories: true)
        guard hdiutil(["create", "-size", "4m", "-fs", "HFS+", "-volname", "condu-test", image.path]),
              hdiutil(["attach", "-nobrowse", "-noautoopen", "-mountpoint", mounts.path, image.path]) else {
            try? fm.removeItem(at: root)
            return nil
        }
    }

    deinit {
        // Never `removeItem` while it is mounted.
        if hdiutil(["detach", "-force", volume.path]) { try? FileManager.default.removeItem(at: root) }
    }

    /// Writes until not one more byte fits.
    func fill() throws {
        let fd = open(volume.appendingPathComponent("filler").path, O_WRONLY | O_CREAT, 0o600)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        defer { close(fd) }
        var size = 1 << 20
        while size > 0 {
            let n = [UInt8](repeating: 7, count: size).withUnsafeBytes { write(fd, $0.baseAddress, size) }
            if n < size { size /= 2 }
        }
        guard fsync(fd) == 0 else { throw POSIXError(.EIO) }
    }
}

@Suite struct FullDiskTests {
    static let canMakeDisks = SmallDisk() != nil

    @Test(.enabled(if: canMakeDisks, "hdiutil can't make a disk image here"))
    func savingOnAFullDiskFailsAndLeavesTheOldFileWhole() throws {
        let disk = try #require(SmallDisk())
        let gate = FileGate(dataDir: disk.volume.appendingPathComponent("data"), tempDir: disk.volume.appendingPathComponent("tmp"),
                            home: disk.root.appendingPathComponent("home"))
        let kept = Kept<[ConduCore.Note]>("notes.json", gate: gate)
        #expect(kept.save([Note(id: 1, text: "Paint for the fence", atMs: 5)]))
        let before = try Data(contentsOf: kept.url)
        try disk.fill()

        #expect(!kept.save([Note(id: 1, text: String(repeating: "longer ", count: 40_000), atMs: 6)]), "it says that it failed")
        #expect(throws: (any Error).self) { try gate.write(Data(count: 300_000), to: kept.url) }
        #expect(try Data(contentsOf: kept.url) == before)
        #expect(kept.load([]).map(\.text) == ["Paint for the fence"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: gate.dataDir.path) == ["notes.json"], "nothing half written stays beside it")

        // Room again: it was the full disk that kept it from saving.
        try FileManager.default.removeItem(at: disk.volume.appendingPathComponent("filler"))
        #expect(kept.save([Note(id: 1, text: String(repeating: "longer ", count: 40_000), atMs: 6)]))
    }

    /// To another disk a result is copied: a file, or a folder of pages.
    @Test(.enabled(if: canMakeDisks, "hdiutil can't make a disk image here"))
    func whatDoesNotFitOnAnotherDiskLeavesNothingThereAndNothingIsWrittenOver() throws {
        let disk = try #require(SmallDisk())
        let (gate, _) = testGate()
        let fm = FileManager.default
        func pages(_ sizes: [Int]) throws -> URL {
            let box = try gate.workFolder().appendingPathComponent("box")
            for (i, size) in sizes.enumerated() { try gate.write(Data(repeating: 1, count: size), to: box.appendingPathComponent("p \(i + 1).png")) }
            return box
        }
        func file(_ text: String) throws -> URL {
            let url = try gate.workFolder().appendingPathComponent("r")
            try gate.write(text, to: url)
            return url
        }
        let stick = disk.volume.appendingPathComponent("out")
        try fm.createDirectory(at: stick, withIntermediateDirectories: true)
        #expect(try gate.deliver(file("first"), to: stick, base: "report", ext: "txt").lastPathComponent == "report.txt")
        #expect(try gate.deliver(file("second"), to: stick, base: "report", ext: "txt").lastPathComponent == "report 2.txt")
        #expect(try String(contentsOf: stick.appendingPathComponent("report.txt"), encoding: .utf8) == "first", "also there nothing is written over")
        #expect(try gate.deliver(pages([100, 200]), to: stick, base: "slides", ext: "").lastPathComponent == "slides")

        let big = try pages([100_000, 9_000_000])
        #expect(throws: (any Error).self) { try gate.deliver(big, to: stick, base: "scan", ext: "") }
        #expect(try fm.contentsOfDirectory(atPath: stick.path).sorted() == ["report 2.txt", "report.txt", "slides"], "no half of it")
        #expect(fm.fileExists(atPath: big.path), "it is still ours, for another folder")
    }
}
