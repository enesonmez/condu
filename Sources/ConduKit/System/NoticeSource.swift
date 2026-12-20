// Reads what macOS' Notification Centre holds, for the Notifications tab.
// Read only: the centre's database is opened for reading and never written
// to, and nothing in the centre is dismissed or changed from here. macOS
// lets an app read that file only with Full Disk Access, which only the
// user can give; without it the tab says so.
//
// The file's layout is macOS' own and not documented: when it can't be read
// the way it is expected, the adapter says "unreadable" and the tab says
// that, rather than guessing.

import AppKit
import ConduCore
import SQLite3

public enum NoticeProblem: Error, Equatable {
    /// macOS doesn't let Condu read the file (no Full Disk Access).
    case needsAccess
    /// The file is there but not laid out as expected.
    case unreadable
}

public protocol NoticeSource: AnyObject {
    /// What the centre holds now, newest first. Slow: done in the background.
    func read() -> Result<[Notice], NoticeProblem>
    /// Where the app with this identifier is, for its icon.
    func appPath(_ appID: String) -> String?
    /// Calls `changed` on the main thread when the centre's file changes, until `unwatch`.
    func watch(_ changed: @escaping () -> Void)
    func unwatch()
}

public final class MacNotices: NoticeSource {
    private let file: URL?
    private var source: DispatchSourceFileSystemObject?
    private var names: [String: String] = [:]
    private let lock = NSLock()
    /// How long to wait before looking again for a file that was deleted or replaced; it doubles while the file stays away.
    private let settle: TimeInterval
    /// Where `changed` is called: the main queue; tests give their own.
    private let queue: DispatchQueue
    /// Counts the watches: a look that was waiting for an older one does nothing.
    private var watches = 0

    /// `file`: the centre's database; nil to look in the places macOS keeps it.
    public init(file: URL? = nil, settle: TimeInterval = 1, queue: DispatchQueue = .main) {
        self.file = file ?? MacNotices.find()
        self.settle = settle
        self.queue = queue
    }

    /// Where macOS keeps the centre's database: in the user's group
    /// containers on newer versions, in the user's own temporary folder on older ones.
    static func find() -> URL? {
        let home = FileGate.realHome()
        var places = [home.appendingPathComponent("Library/Group Containers/group.com.apple.usernoted/db2/db")]
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        if confstr(_CS_DARWIN_USER_DIR, &buffer, buffer.count) > 0 {
            places.append(URL(fileURLWithPath: String(cString: buffer)).appendingPathComponent("com.apple.notificationcenter/db2/db"))
        }
        // The first that is there; when neither can even be seen, the newer place is the one access is needed for.
        return places.first { FileManager.default.fileExists(atPath: $0.path) } ?? places.first
    }

    public func read() -> Result<[Notice], NoticeProblem> {
        guard let file = file, FileManager.default.isReadableFile(atPath: file.path) else { return .failure(.needsAccess) }
        var db: OpaquePointer?
        guard sqlite3_open_v2(file.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = db else {
            sqlite3_close(db)
            return .failure(.needsAccess)
        }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 300)
        let sql = """
        SELECT r.rec_id, a.identifier, r.data, r.delivered_date FROM record r LEFT JOIN app a ON a.app_id = r.app_id
        ORDER BY r.delivered_date DESC LIMIT \(Notices.most)
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let rows = statement else { return .failure(.unreadable) }
        defer { sqlite3_finalize(rows) }
        var out: [Notice] = []
        var step = sqlite3_step(rows)
        while step == SQLITE_ROW {
            let id = Int(sqlite3_column_int64(rows, 0))
            let appID = sqlite3_column_text(rows, 1).map { String(cString: $0) } ?? ""
            let delivered = sqlite3_column_type(rows, 3) == SQLITE_NULL ? nil : sqlite3_column_double(rows, 3)
            if let bytes = sqlite3_column_blob(rows, 2) {
                let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(rows, 2)))
                if let plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any],
                   let notice = Notices.read(id: id, appID: MacNotices.plain(appID), data: plist, delivered: delivered, appName: { self.name($0) }) {
                    out.append(notice)
                }
            }
            step = sqlite3_step(rows)
        }
        return step == SQLITE_DONE ? .success(out) : .failure(.unreadable)
    }

    /// macOS writes some of its own senders as "_system_center_:com.apple.…".
    static func plain(_ appID: String) -> String {
        appID.split(separator: ":").last.map(String.init) ?? appID
    }

    private func name(_ appID: String) -> String {
        let id = MacNotices.plain(appID)
        lock.lock()
        defer { lock.unlock() }
        if let have = names[id] { return have }
        var found = Notices.fallbackName(id)
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            found = (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
        }
        names[id] = found
        return found
    }

    public func appPath(_ appID: String) -> String? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: MacNotices.plain(appID))?.path
    }

    public func watch(_ changed: @escaping () -> Void) {
        unwatch()
        attach(changed, watch: watches, retryAfter: nil)
    }

    /// Opens the file beside the database, or the database, and tells `changed` of what happens to it. When it
    /// was deleted or replaced the open one is useless: tell, and start again after a moment. `retryAfter` is
    /// set once that happened: a file that is still away is looked for again, slower each time.
    private func attach(_ changed: @escaping () -> Void, watch: Int, retryAfter: TimeInterval?) {
        guard let file = file, watch == watches else { return }
        // What the centre writes goes into the file beside the database first.
        let wal = file.path + "-wal"
        let fd = open(FileManager.default.fileExists(atPath: wal) ? wal : file.path, O_EVTONLY)
        guard fd >= 0 else {
            if let wait = retryAfter { later(changed, watch, min(wait * 2, 30)) }
            return
        }
        let s = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .extend, .delete, .rename],
                                                              queue: queue)
        s.setEventHandler { [weak self, weak s] in
            changed()
            guard let self = self, let s = s, !s.data.isDisjoint(with: [.delete, .rename]), watch == self.watches else { return }
            s.cancel()
            self.later(changed, watch, self.settle)
        }
        s.setCancelHandler { close(fd) }
        s.resume()
        source = s
        // What was written since the old file went was heard by nobody.
        if retryAfter != nil { changed() }
    }

    private func later(_ changed: @escaping () -> Void, _ watch: Int, _ wait: TimeInterval) {
        queue.asyncAfter(deadline: .now() + wait) { [weak self] in
            self?.attach(changed, watch: watch, retryAfter: wait)
        }
    }

    public func unwatch() {
        watches += 1
        source?.cancel()
        source = nil
    }
}

/// A centre that is only told: no test reads the user's real notifications.
public final class ScriptedNotices: NoticeSource {
    public var answer: Result<[Notice], NoticeProblem> = .success([])
    public private(set) var reads = 0
    /// How many times an app's place was asked for.
    public private(set) var pathsAsked = 0
    private var changed: (() -> Void)?

    public init() {}

    public func read() -> Result<[Notice], NoticeProblem> {
        reads += 1
        return answer
    }

    public func appPath(_ appID: String) -> String? {
        pathsAsked += 1
        return "/Applications/\(Notices.fallbackName(appID)).app"
    }
    public func watch(_ changed: @escaping () -> Void) { self.changed = changed }
    public func unwatch() { changed = nil }
    public var watched: Bool { changed != nil }

    /// As if the centre's file had changed.
    public func say() { changed?() }
}

public extension Services {
    var notices: NoticeSource { self.get("notices") { MacNotices() as NoticeSource } }
}
