// What an update is and when one is taken: the feed's file, which version
// counts as newer, and the text its signature is made over. (pure)
//
// The feed is a small JSON file at the address `[update] feed` names:
//
//   { "version": "0.2.0", "url": "https://…/Condu-0.2.0.zip", "size": 3012345,
//     "sha256": "<64 hex letters>", "signature": "<base64>" }
//
// The signature is over `signed`: the app's id, the version, the size and the
// hash. Nothing of those can be changed without the key, and the package is
// tied to them by its hash, so where it comes from (`url`) needs no signing.
// Who checks the signature, fetches the package and puts it in place is
// `Updater` (ConduKit).

import Foundation

public struct UpdateFeed: Equatable {
    public let version: String
    public let url: String
    public let size: Int
    public let sha256: String
    public let signature: Data

    /// The most the feed's file may weigh.
    public static let mostFeedBytes = 16 * 1024
    /// The most a package may weigh: the app itself may not pass 10 MB.
    public static let mostBytes = 16 * 1024 * 1024

    private struct File: Decodable {
        let version: String, url: String, size: Int, sha256: String, signature: String
    }

    /// Nil for anything that is not a whole feed with sensible values: nothing of a half-read one is used.
    public init?(json: Data) {
        guard json.count <= UpdateFeed.mostFeedBytes, let f = try? JSONDecoder().decode(File.self, from: json),
              Versions.parts(f.version) != nil, NetRules.allowed(f.url), (1...UpdateFeed.mostBytes).contains(f.size),
              f.sha256.utf8.count == 64, f.sha256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
              let signature = Data(base64Encoded: f.signature), !signature.isEmpty else { return nil }
        (version, url, size, sha256, self.signature) = (f.version, f.url, f.size, f.sha256, signature)
    }

    /// What the signature is made over.
    public var signed: Data { UpdateFeed.signed(version: version, size: size, sha256: sha256) }

    public static func signed(version: String, size: Int, sha256: String) -> Data {
        Data("\(FileGate.bundleID)\n\(version)\n\(size)\n\(sha256)\n".utf8)
    }
}

public enum Versions {
    /// "1.2.10" as its numbers; nil for anything else ("1.2-beta", "1..2", "").
    public static func parts(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false).map { p in
            p.utf8.count <= 6 && !p.isEmpty && p.utf8.allSatisfy { (48...57).contains($0) } ? Int(p) : nil
        }
        return parts.count <= 4 && !parts.contains(nil) ? parts.compactMap { $0 } : nil
    }

    /// Whether `a` comes after `b`: by numbers, a part left out counting as 0. False when either is no version.
    public static func isNewer(_ a: String, than b: String) -> Bool {
        guard let a = parts(a), let b = parts(b) else { return false }
        for i in 0..<max(a.count, b.count) {
            let (x, y) = (i < a.count ? a[i] : 0, i < b.count ? b[i] : 0)
            if x != y { return x > y }
        }
        return false
    }
}
