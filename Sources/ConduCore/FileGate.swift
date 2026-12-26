// The one door every file Condu writes, moves or deletes goes through.
//
// Condu must never touch the system's files. So nothing in the app calls
// FileManager or Data.write for a change on disk by itself: it asks the gate,
// and the gate says no to anything outside a short list of places:
//
//   - the data folder (settings, notes, history…),
//   - Condu's own folder for temporary files,
//   - a file or folder the user picked for a result (a converted file:
//     beside the original the user gave, or in a folder they chose; a
//     screenshot: in the folder the settings name). Such a result is never
//     written in place: it is made in Condu's temporary folder and then
//     moved there under a name nothing has yet (`deliver`),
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
        let temp = usersTemp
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

    /// The path with links followed, also when the last parts don't exist yet. (Not tidied up first: a `..` after a
    /// link leads up from where the link goes.)
    public static func resolved(_ url: URL) -> URL {
        var missing: [String] = []
        var path = url.absoluteURL.path
        while path.count > 1, !FileManager.default.fileExists(atPath: path) {
            missing.insert((path as NSString).lastPathComponent, at: 0)
            path = (path as NSString).deletingLastPathComponent
        }
        var out = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        for part in missing { out = out.appendingPathComponent(part) }
        out = out.standardizedFileURL
        // A `..` among the parts that aren't there leads back to ones that are, and those may be links.
        return missing.contains("..") ? resolved(out) : out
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
        let own = bundle
        lock.unlock()

        if isOurs(path) { return true }
        guard let own = own else { return false }
        return FileGate.isInside(path, own) || path == own + ".new"
    }

    /// Condu's own places. (Looked at first: the temporary folder lives under /private/var.)
    private func isOurs(_ path: String) -> Bool {
        FileGate.isInside(path, dataDir.path) || FileGate.isInside(path, tempDir.path) || path == FileGate.resolved(launchAgent).path
    }

    /// Places nothing of the user's is ever put, whoever picked them.
    private func isNobodys(_ path: String) -> Bool {
        if path == "/" || path == home.path { return true }
        for root in FileGate.systemRoots where FileGate.isInside(path, root) { return true }
        // The Library holds other apps' settings and data: none of it is ours.
        return FileGate.isInside(path, home.appendingPathComponent("Library").path)
    }

    /// Whether a result may be put into `folder` at all, if the user picks
    /// it: no system place and not the Library. Asks nothing of the disk.
    public func canDeliver(to folder: URL) -> Bool {
        let inFolder = FileGate.resolved(folder).path
        guard inFolder != "/" else { return false }
        let path = FileGate.resolved(folder.appendingPathComponent("x")).path
        // The user's own temporary folders are under /private/var, which is otherwise the system's.
        return isOurs(path) || FileGate.usersTemp.contains { FileGate.isInside(path, $0) } || !isNobodys(path)
    }

    /// Where this user's temporary files are. (Following links turns /tmp into /private/tmp, so both are named.)
    static let usersTemp = [resolved(URL(fileURLWithPath: NSTemporaryDirectory())).path, "/private/tmp", "/tmp"]

    public func check(_ url: URL) throws {
        guard allows(url) else { throw FileGateError.refused(url.path) }
    }

    // MARK: Changing files

    /// Written whole or not at all: to another file first (macOS picks where: on this one, a folder of the
    /// user's temporary items), then moved over.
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

    /// As `check`, and not one of our two folders itself: what is in them may go, they may not.
    private func checkBelow(_ url: URL) throws {
        try check(url)
        guard ![dataDir.path, tempDir.path].contains(FileGate.resolved(url).path) else { throw FileGateError.refused(url.path) }
    }

    public func remove(_ url: URL) throws {
        try checkBelow(url)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    public func move(_ from: URL, to: URL) throws {
        try checkBelow(from)
        try check(to)
        try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: from, to: to)
    }

    /// Two things of ours on one disk change places in a single step: at no moment is either one missing.
    public func swap(_ a: URL, _ b: URL) throws {
        try checkBelow(a)
        try checkBelow(b)
        // What was just written is asked onto the disk first: after the step there is no going back to the other.
        sync_volume_np(a.path, SYNC_VOLUME_FULLSYNC | SYNC_VOLUME_WAIT)
        guard renamex_np(a.path, b.path, UInt32(RENAME_SWAP)) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }

    /// Copies a file the user has into a place of ours; `from` is only read.
    public func copy(_ from: URL, to: URL) throws {
        try check(to)
        try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: from, to: to)
    }

    // MARK: Results for the user

    /// A new, empty folder of ours to make a result in (under the temporary
    /// folder). Whoever asks removes it when the work is done (`remove`).
    public func workFolder() throws -> URL {
        let url = tempDir.appendingPathComponent("work-\(UUID().uuidString.prefix(12).lowercased())", isDirectory: true)
        try makeDirectory(url)
        return url
    }

    /// Removes work folders nobody came back for (the app quit in the middle
    /// of a job): only ones older than `age`, so another Condu's job that is
    /// still running keeps its folder. Gives how many went.
    @discardableResult
    public func sweepWork(olderThan age: TimeInterval = 24 * 3600, now: Date = Date()) -> Int {
        let fm = FileManager.default
        var gone = 0
        for name in (try? fm.contentsOfDirectory(atPath: tempDir.path)) ?? [] where name.hasPrefix("work-") {
            let url = tempDir.appendingPathComponent(name, isDirectory: true)
            guard let changed = (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date,
                  now.timeIntervalSince(changed) > age, (try? remove(url)) != nil else { continue }
            gone += 1
        }
        return gone
    }

    /// Hands a finished result to the user: moves `made` (a file or a
    /// folder in one of Condu's own places) into `folder` under a name
    /// nothing has yet: "report.pdf", "report 2.pdf"… Nothing is ever
    /// overwritten, also when another program takes the name in between,
    /// because a move onto something that is there fails and the next name
    /// is tried.
    ///
    /// Calling this is the grant: `folder` must be one the user picked for
    /// this result, which means the folder of a file they gave to convert, a
    /// folder they chose, or the screenshots folder of the settings. System
    /// places and the Library are refused whoever picked them. `create`
    /// makes `folder` first if it is missing (the screenshots folder).
    @discardableResult
    public func deliver(_ made: URL, to folder: URL, base: String, ext: String, create: Bool = false) throws -> URL {
        let from = FileGate.resolved(made).path
        guard FileGate.isInside(from, dataDir.path) || FileGate.isInside(from, tempDir.path), from != dataDir.path, from != tempDir.path else {
            throw FileGateError.refused(made.path)
        }
        let name = FileGate.cleanName(base)
        guard canDeliver(to: folder), !name.isEmpty else { throw FileGateError.refused(folder.path) }
        let fm = FileManager.default
        var isFolder: ObjCBool = false
        if !fm.fileExists(atPath: folder.path, isDirectory: &isFolder) {
            guard create else { throw FileGateError.refused(folder.path) }
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        } else if !isFolder.boolValue {
            throw FileGateError.refused(folder.path)
        }
        for n in 1...FileGate.mostNames {
            let leaf = (n == 1 ? name : "\(name) \(n)") + (ext.isEmpty ? "" : ".\(ext)")
            let to = folder.appendingPathComponent(leaf)
            if try FileGate.moveUnlessThere(made, to) { return to }
        }
        throw POSIXError(.EEXIST)
    }

    /// Moves `from` to `to` only if nothing is called `to`: true when it
    /// moved, false when the name is taken. The check and the move are one
    /// step of the system's (`RENAME_EXCL`, `O_EXCL`), so a file another
    /// program makes in between is never replaced. To another disk the
    /// file is copied under the same rule and the original of ours removed.
    private static func moveUnlessThere(_ from: URL, _ to: URL) throws -> Bool {
        if renamex_np(from.path, to.path, UInt32(RENAME_EXCL)) == 0 { return true }
        switch errno {
        case EEXIST, ENOTEMPTY: return false
        // Another disk, or one that can't do the step above: copy, still only onto nothing.
        case EXDEV, ENOTSUP: break
        case let code: throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
        var isFolder: ObjCBool = false
        let fm = FileManager.default
        guard fm.fileExists(atPath: from.path, isDirectory: &isFolder) else { throw POSIXError(.ENOENT) }
        if isFolder.boolValue {
            // The folder is made by us or not at all; what goes into it then is ours to write.
            guard mkdir(to.path, 0o755) == 0 else {
                if errno == EEXIST { return false }
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            do {
                for name in try fm.contentsOfDirectory(atPath: from.path) {
                    try fm.copyItem(at: from.appendingPathComponent(name), to: to.appendingPathComponent(name))
                }
            } catch {
                // Half of it (a full disk) would look like a finished result.
                try? fm.removeItem(at: to)
                throw error
            }
        } else {
            guard copyfile(from.path, to.path, nil, copyfile_flags_t(COPYFILE_ALL | COPYFILE_EXCL)) == 0 else {
                if errno == EEXIST { return false }
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        }
        try? fm.removeItem(at: from)
        return true
    }

    /// How many names `deliver` tries before it gives up.
    static let mostNames = 1000

    /// A file's name without what a name may not hold: no folder inside it,
    /// no dot at its start (a hidden file), nothing a disk refuses.
    public static func cleanName(_ name: String) -> String {
        let bad = CharacterSet(charactersIn: "/:\\").union(.controlCharacters).union(.newlines)
        var out = String(name.unicodeScalars.map { bad.contains($0) ? "_" : Character($0) })
        out = out.trimmingCharacters(in: .whitespaces)
        while out.hasPrefix(".") { out.removeFirst() }
        return String(out.prefix(200))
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
