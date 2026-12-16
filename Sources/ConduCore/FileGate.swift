// The one door every file Condu writes, moves or deletes goes through.
//
// Condu must never touch the system's files. So nothing in the app calls
// FileManager or Data.write for a change on disk by itself: it asks the gate,
// and the gate says no to anything outside a short list of places:
//
//   - the data folder (settings, notes, history…),
//   - Condu's own folder for temporary files,
//   - a file or folder the user picked for a result (a converted file),
//   - its own launch agent, on the macOS versions that need one,
//   - its own app bundle, only while an update is put in place.
//
// System folders are refused even when the user picked them.

import Foundation

public enum FileGateError: Error, Equatable, CustomStringConvertible {
    case refused(String)

    public var description: String {
        switch self {
        case .refused(let path): return "Condu doesn't write to \(path)"
        }
    }
}

public final class FileGate {
    public static let bundleID = "dev.condu.mac"

    public let dataDir: URL
    public let tempDir: URL
    public let home: URL
    private let lock = NSLock()
    private var granted: [String] = []
    private var bundle: String?

    /// The gate the app uses. Set once at the start (`open`); tests make their own.
    public private(set) static var shared = FileGate(
        dataDir: FileGate.defaultDataDir(), tempDir: FileGate.defaultTempDir(), home: FileGate.realHome())

    public static func open(dataDir: URL) {
        shared = FileGate(dataDir: dataDir, tempDir: defaultTempDir(), home: realHome())
    }

    /// Whether `url` may be the data folder: the usual one, or one somebody
    /// named (`--data-dir`) that is no system place and nobody else's Library folder.
    public static func canHoldData(_ url: URL, home: URL = realHome()) -> Bool {
        let path = resolved(url).path
        let h = resolved(home)
        if path == resolved(h.appendingPathComponent("Library/Application Support/Condu")).path { return true }
        if path == "/" || path == h.path { return false }
        // Temporary folders are under /private/var and /private/tmp: fine for a test's data.
        // (Following links turns /private/tmp into /tmp, so both are named.)
        let temp = [resolved(URL(fileURLWithPath: NSTemporaryDirectory())).path, "/private/tmp", "/tmp"]
        if temp.contains(path) { return false }
        if temp.contains(where: { isInside(path, $0) }) { return true }
        for root in systemRoots where isInside(path, root) { return false }
        if isInside(path, "/private") { return false }
        return !isInside(path, h.appendingPathComponent("Library").path)
    }

    public init(dataDir: URL, tempDir: URL, home: URL) {
        self.dataDir = FileGate.resolved(dataDir)
        self.tempDir = FileGate.resolved(tempDir)
        self.home = FileGate.resolved(home)
    }

    public static func realHome() -> URL {
        URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    public static func defaultDataDir() -> URL {
        realHome().appendingPathComponent("Library/Application Support/Condu", isDirectory: true)
    }

    public static func defaultTempDir() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true).appendingPathComponent(bundleID, isDirectory: true)
    }

    /// The path with links followed, also when the last parts don't exist yet.
    public static func resolved(_ url: URL) -> URL {
        var missing: [String] = []
        var existing = url.standardizedFileURL
        let fm = FileManager.default
        while existing.path != "/", !fm.fileExists(atPath: existing.path) {
            missing.insert(existing.lastPathComponent, at: 0)
            existing = existing.deletingLastPathComponent()
        }
        var out = existing.resolvingSymlinksInPath()
        for part in missing { out = out.appendingPathComponent(part) }
        return out.standardizedFileURL
    }

    static func isInside(_ path: String, _ root: String) -> Bool {
        path == root || path.hasPrefix(root.hasSuffix("/") ? root : root + "/")
    }

    /// Places that are never written to, whatever else is allowed.
    static let systemRoots = [
        "/System", "/Library", "/usr", "/bin", "/sbin", "/etc", "/var", "/private/etc", "/private/var", "/opt",
        "/cores", "/dev", "/Applications", "/Network", "/Volumes/Recovery",
    ]

    // MARK: Asking

    /// A folder or file the user picked for results. System places are still refused.
    public func grant(_ url: URL) {
        let path = FileGate.resolved(url).path
        lock.lock()
        if !granted.contains(path) { granted.append(path) }
        lock.unlock()
    }

    /// Lets Condu replace its own bundle; only the updater asks for this.
    public func grantOwnBundle(_ url: URL?) {
        lock.lock()
        bundle = url.map { FileGate.resolved($0).path }
        lock.unlock()
    }

    public var launchAgent: URL {
        home.appendingPathComponent("Library/LaunchAgents/\(FileGate.bundleID).plist")
    }

    public func allows(_ url: URL) -> Bool {
        let path = FileGate.resolved(url).path
        lock.lock()
        let grants = granted
        let own = bundle
        lock.unlock()

        // Condu's own places first: the temporary folder lives under /private/var.
        if FileGate.isInside(path, dataDir.path) || FileGate.isInside(path, tempDir.path) { return true }
        if path == FileGate.resolved(launchAgent).path { return true }
        if let own = own, FileGate.isInside(path, own) || path == own + ".new" || path == own + ".old" { return true }

        if path == "/" || path == home.path { return false }
        for root in FileGate.systemRoots where FileGate.isInside(path, root) { return false }
        // The Library holds other apps' settings and data: none of it is ours.
        if FileGate.isInside(path, home.appendingPathComponent("Library").path) { return false }
        return grants.contains { FileGate.isInside(path, $0) }
    }

    public func check(_ url: URL) throws {
        guard allows(url) else { throw FileGateError.refused(url.path) }
    }

    // MARK: Changing files

    /// Written whole or not at all: to a file beside it first, then moved over.
    public func write(_ data: Data, to url: URL) throws {
        try check(url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    /// As `write`, and only the user may read it (a key).
    public func writePrivate(_ data: Data, to url: URL) throws {
        try write(data, to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    public func write(_ text: String, to url: URL) throws {
        try write(Data(text.utf8), to: url)
    }

    public func makeDirectory(_ url: URL) throws {
        try check(url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    public func remove(_ url: URL) throws {
        try check(url)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    public func move(_ from: URL, to: URL) throws {
        try check(from)
        try check(to)
        try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: from, to: to)
    }

    /// Copies a file the user has into a place of ours; `from` is only read.
    public func copy(_ from: URL, to: URL) throws {
        try check(to)
        try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: from, to: to)
    }

    /// A name in `folder` that isn't taken: "report.pdf", "report 2.pdf"… Nothing is ever overwritten.
    public static func freeName(in folder: URL, base: String, ext: String) -> URL {
        let fm = FileManager.default
        var n = 1
        while true {
            let name = n == 1 ? base : "\(base) \(n)"
            let url = folder.appendingPathComponent(ext.isEmpty ? name : "\(name).\(ext)")
            if !fm.fileExists(atPath: url.path) { return url }
            n += 1
        }
    }
}
