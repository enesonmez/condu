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
}
