// Seals private clipboard text before it touches the disk (AES-GCM). The
// key is kept in the user's login Keychain, where only this user's session
// gets at it; another account or another Mac can't read what was sealed.
// With a data folder of its own (`--data-dir`, tests) the key is a file in
// that folder instead, so the user's Keychain is never touched by a test.

import CryptoKit
import ConduCore
import AppKit
import Security

public protocol Sealer: AnyObject {
    func seal(_ text: String) -> String?
    func open(_ sealed: String) -> String?
}

public final class KeychainSeal: Sealer {
    private let gate: FileGate
    private var key: SymmetricKey?
    private static let service = FileGate.bundleID
    private static let account = "clipboard-key"

    public init(gate: FileGate) {
        self.gate = gate
    }

    private var usesKeychain: Bool {
        gate.dataDir.path == FileGate.resolved(FileGate.defaultDataDir()).path
    }

    private func loadKey() -> SymmetricKey? {
        if let k = key { return k }
        let bytes = usesKeychain ? keychainKey() : fileKey()
        key = bytes.map { SymmetricKey(data: $0) }
        return key
    }

    private func fileKey() -> Data? {
        let url = gate.dataDir.appendingPathComponent("seal.key")
        if let have = try? Data(contentsOf: url), have.count == 32 { return have }
        let fresh = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        do {
            try gate.writePrivate(fresh, to: url)
            return fresh
        } catch {
            return nil
        }
    }

    private func keychainKey() -> Data? {
        let find: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: KeychainSeal.service,
            kSecAttrAccount as String: KeychainSeal.account, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var found: CFTypeRef?
        if SecItemCopyMatching(find as CFDictionary, &found) == errSecSuccess, let data = found as? Data, data.count == 32 { return data }
        let fresh = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: KeychainSeal.service,
            kSecAttrAccount as String: KeychainSeal.account, kSecValueData as String: fresh,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecAttrLabel as String: "Condu clipboard key",
        ]
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess ? fresh : nil
    }

    public func seal(_ text: String) -> String? {
        guard let key = loadKey(), let box = try? AES.GCM.seal(Data(text.utf8), using: key), let all = box.combined else { return nil }
        return all.base64EncodedString()
    }

    public func open(_ sealed: String) -> String? {
        guard let key = loadKey(), let data = Data(base64Encoded: sealed), let box = try? AES.GCM.SealedBox(combined: data),
              let plain = try? AES.GCM.open(box, using: key) else { return nil }
        return String(data: plain, encoding: .utf8)
    }

    /// A short name for a picture or anything else, from what it is made of.
    public static func fingerprint(_ data: Data) -> String {
        SHA256.hash(data: data).prefix(10).map { String(format: "%02x", $0) }.joined()
    }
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

/// A short sound when something is over (a timer).
public final class Chime {
    public var play: (String) -> Void = { NSSound(named: NSSound.Name($0))?.play() }
    public init() {}
}

public extension Services {
    func sealer(_ gate: FileGate) -> Sealer { self.get("seal") { KeychainSeal(gate: gate) as Sealer } }
    var volumes: VolumeSource { self.get("volumes") { MacVolumes() as VolumeSource } }
    var chime: Chime { self.get("chime") { Chime() } }
}
