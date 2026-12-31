// Seals what must not be readable on the disk (AES-GCM): the links of followed
// calendars and private clipboard text. Below it: the drives (`MacVolumes`) and
// the sounds (`Chime`). The key is kept in the user's login
// Keychain, where only this user's session gets at it: another account can't
// read what was sealed, nor does the data folder alone open elsewhere. With
// a data folder of its own (`--data-dir`, tests) the key is a file in that
// folder instead, so the user's Keychain is never touched by a test.
//
// macOS lets the copy of Condu that made the key read it without a word, but
// takes a newly built or updated one (ad hoc signed) for another app and asks
// for the user's password. So the key is only ever read quietly, which fails
// when macOS would have to ask, and `unlock` alone lets it ask: after the user
// has pressed the button that says so.

import CryptoKit
import ConduCore
import AppKit
import Security

public protocol Sealer: AnyObject {
    /// Neither of these two ever makes macOS ask: without the key they give nil.
    func seal(_ text: String) -> String?
    func open(_ sealed: String) -> String?
    /// There is a key, and macOS would ask the user before Condu may use it.
    var asks: Bool { get }
    /// Gets the key, letting macOS ask, and says whether it is there now.
    /// Waits for the user's answer: never on the main thread.
    func unlock() -> Bool
}

extension Sealer {
    /// The user pressed the button: macOS may ask now. Its window waits for the answer, so in the background; `then` hears it on the main thread.
    func unlock(on work: Work, _ then: @escaping (Bool) -> Void) {
        work.run {
            let got = self.unlock()
            work.main { then(got) }
        }
    }
}

public final class KeychainSeal: Sealer {
    /// What macOS calls the key when it asks. One made by an earlier Condu
    /// keeps its old name, "Condu clipboard key": changing an item's name is
    /// itself something macOS asks the user about, even while its questions
    /// are switched off.
    static let label = "Condu key for calendar links and private copies"
    static let service = FileGate.bundleID
    static let account = "clipboard-key"

    private let gate: FileGate
    /// Another Keychain than the user's, for tests.
    private let keychain: SecKeychain?
    private var held: SymmetricKey?
    private let heldLock = NSLock()
    /// One at a time at the Keychain: whether macOS may ask holds for the whole app.
    private let door = NSLock()

    public init(gate: FileGate) {
        self.gate = gate
        keychain = nil
    }

    init(gate: FileGate, keychain: SecKeychain) {
        self.gate = gate
        self.keychain = keychain
    }

    private var key: SymmetricKey? {
        get { heldLock.lock(); defer { heldLock.unlock() }; return held }
        set { heldLock.lock(); held = newValue; heldLock.unlock() }
    }

    private var usesKeychain: Bool {
        keychain != nil || gate.dataDir.path == FileGate.resolved(FileGate.defaultDataDir()).path
    }

    private enum Found {
        case key(SymmetricKey), none, refused
    }

    /// The key as it is now; none is made.
    private func find(asking: Bool) -> Found {
        if let k = key { return .key(k) }
        guard usesKeychain else { return fileKey().map { .key($0) } ?? .refused }
        // While macOS waits for the user's answer nobody else waits with it.
        if asking { door.lock() } else if !door.try() { return .refused }
        defer { door.unlock() }
        // (The one before may have got it.)
        if let k = key { return .key(k) }
        Quiet.allowed(false)
        defer { Quiet.allowed(true) }
        var found = read()
        if asking, case .refused = found {
            Quiet.allowed(true)
            found = read()
        }
        if case .key(let k) = found { key = k }
        return found
    }

    private func fileKey() -> SymmetricKey? {
        let url = gate.dataDir.appendingPathComponent("seal.key")
        if let have = try? Data(contentsOf: url), have.count == 32 {
            key = SymmetricKey(data: have)
            return key
        }
        // One that is there and can't be read isn't replaced: what it sealed would be lost.
        let fm = FileManager.default
        guard !fm.fileExists(atPath: url.path) || fm.isReadableFile(atPath: url.path) else { return nil }
        let fresh = SymmetricKey(size: .bits256)
        do {
            try gate.writePrivate(fresh.withUnsafeBytes { Data($0) }, to: url)
            key = fresh
            return fresh
        } catch {
            return nil
        }
    }

    private var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: KeychainSeal.service,
         kSecAttrAccount as String: KeychainSeal.account]
    }

    private func query(_ more: [String: Any]) -> CFDictionary {
        var q = item.merging(more) { $1 }
        if let k = keychain { q[kSecMatchSearchList as String] = [k] }
        return q as CFDictionary
    }

    private func read() -> Found {
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]), &out)
        if status == errSecItemNotFound { return .none }
        guard status == errSecSuccess, let data = out as? Data, data.count == 32 else { return .refused }
        return .key(SymmetricKey(data: data))
    }

    /// The key, made if there is none yet. (macOS doesn't ask about a new one.)
    private func findOrMake(asking: Bool) -> SymmetricKey? {
        switch find(asking: asking) {
        case .key(let k): return k
        case .refused: return nil
        case .none: break
        }
        door.lock()
        defer { door.unlock() }
        if let k = key { return k }
        let fresh = SymmetricKey(size: .bits256)
        var add = item
        add[kSecValueData as String] = fresh.withUnsafeBytes { Data($0) }
        add[kSecAttrLabel as String] = KeychainSeal.label
        if let k = keychain { add[kSecUseKeychain as String] = k }
        guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { return nil }
        key = fresh
        return fresh
    }

    public var asks: Bool {
        if case .refused = find(asking: false) { return true }
        return false
    }

    public func unlock() -> Bool { findOrMake(asking: true) != nil }

    public func seal(_ text: String) -> String? {
        guard let key = findOrMake(asking: false), let box = try? AES.GCM.seal(Data(text.utf8), using: key), let all = box.combined else { return nil }
        return all.base64EncodedString()
    }

    public func open(_ sealed: String) -> String? {
        guard case .key(let key) = find(asking: false), let data = Data(base64Encoded: sealed),
              let box = try? AES.GCM.SealedBox(combined: data), let plain = try? AES.GCM.open(box, using: key) else { return nil }
        return String(data: plain, encoding: .utf8)
    }

    /// A short name for a picture or anything else, from what it is made of.
    public static func fingerprint(_ data: Data) -> String {
        SHA256.hash(data: data).prefix(10).map { String(format: "%02x", $0) }.joined()
    }
}

/// Whether macOS may ask the user when this app reads the Keychain. The two
/// newer ways to say no in the query itself (`kSecUseAuthenticationUI` and an
/// `LAContext` without interaction) don't hold for the login Keychain: macOS
/// asked all the same when it was tried (macOS 26). The call is public, but
/// marked as old; it is reached through a protocol so the build stays without warnings.
private protocol QuietCall { static func allowed(_ yes: Bool) }
private enum Quiet {
    static func allowed(_ yes: Bool) { (Call.self as QuietCall.Type).allowed(yes) }

    private enum Call: QuietCall {
        @available(macOS, deprecated: 10.10)
        static func allowed(_ yes: Bool) { SecKeychainSetUserInteractionAllowed(yes) }
    }
}

/// Stands in for the key in tests: `locked` is a Mac that would ask, `answer`
/// what the user then says. Seals with a key file in the test's data folder.
public final class ScriptedSeal: Sealer {
    private let real: KeychainSeal
    public var locked: Bool
    public var answer = true
    /// How often macOS would have asked.
    public private(set) var asked = 0

    public init(gate: FileGate, locked: Bool = false) {
        real = KeychainSeal(gate: gate)
        self.locked = locked
    }

    public var asks: Bool { locked }

    public func unlock() -> Bool {
        guard locked else { return true }
        asked += 1
        if answer { locked = false }
        return answer
    }

    public func seal(_ text: String) -> String? { locked ? nil : real.seal(text) }
    public func open(_ sealed: String) -> String? { locked ? nil : real.open(sealed) }
}

/// The drives the Mac has mounted.
public struct VolumeInfo: Equatable {
    public var name: String
    public var path: String
    public var total: Int64
    public var free: Int64
    public var ejectable: Bool

    public init(name: String, path: String, total: Int64, free: Int64, ejectable: Bool) {
        self.name = name
        self.path = path
        self.total = total
        self.free = free
        self.ejectable = ejectable
    }

    public var used: Double { total > 0 ? 1 - Double(free) / Double(total) : 0 }
}

public protocol VolumeSource: AnyObject {
    func volumes() -> [VolumeInfo]
    func eject(_ path: String, _ done: @escaping (Bool) -> Void)
    /// Calls `changed` on the main thread when a drive comes or goes, until `unwatch`.
    func watch(_ changed: @escaping () -> Void)
    func unwatch()
}

public final class MacVolumes: VolumeSource {
    private var observers: [NSObjectProtocol] = []

    public init() {}

    public func watch(_ changed: @escaping () -> Void) {
        unwatch()
        let ws = NSWorkspace.shared.notificationCenter
        observers = [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification].map {
            ws.addObserver(forName: $0, object: nil, queue: .main) { _ in changed() }
        }
    }

    public func unwatch() {
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
    }

    public func volumes() -> [VolumeInfo] {
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
                                      .volumeAvailableCapacityKey, .volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsBrowsableKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        var out: [VolumeInfo] = []
        for url in urls {
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.volumeIsBrowsable ?? true, let total = v.volumeTotalCapacity,
                  total > 0 else { continue }
            let free = v.volumeAvailableCapacityForImportantUsage.flatMap { $0 > 0 ? $0 : nil } ?? Int64(v.volumeAvailableCapacity ?? 0)
            out.append(VolumeInfo(name: v.volumeName ?? url.lastPathComponent, path: url.path, total: Int64(total), free: free,
                                  ejectable: (v.volumeIsEjectable ?? false) || (v.volumeIsRemovable ?? false)))
        }
        return out
    }

    public func eject(_ path: String, _ done: @escaping (Bool) -> Void) {
        let url = URL(fileURLWithPath: path)
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = (try? NSWorkspace.shared.unmountAndEjectDevice(at: url)) != nil
            DispatchQueue.main.async { done(ok) }
        }
    }
}

/// A short sound of macOS' own: a timer that is over, an event or a reminder.
public final class Chime {
    public var play: (String) -> Void = { NSSound(named: NSSound.Name($0))?.play() }
    public init() {}
}

public extension Services {
    func sealer(_ gate: FileGate) -> Sealer { self.get("seal") { KeychainSeal(gate: gate) as Sealer } }
    var volumes: VolumeSource { self.get("volumes") { MacVolumes() as VolumeSource } }
    var chime: Chime { self.get("chime") { Chime() } }
}
