// What Condu may ask of the internet, as rules that can be tested without
// it: only https, only what the user turned on, never more than a set size.
// The requests themselves are made by `Net` (ConduKit).

import Foundation

public enum NetRules {
    public static let userAgent = "Condu/\(conduVersion)"
    /// Larger answers are refused unless the caller says otherwise.
    public static let mostBytes = 40 * 1024 * 1024
    /// An answer is waited for this long (seconds).
    public static let patience = 20.0

    /// A value for a query: everything but letters, digits and `-_.~` is
    /// written as %XX.
    public static func encode(_ s: String) -> String {
        var out = ""
        for b in s.utf8 {
            switch b {
            case 65...90, 97...122, 48...57, 45, 95, 46, 126: out.append(Character(UnicodeScalar(b)))
            default: out += String(format: "%%%02X", b)
            }
        }
        return out
    }

    /// Whether an address may be asked at all: https, with a host.
    public static func allowed(_ address: String) -> Bool {
        guard let u = URLComponents(string: address), u.scheme?.lowercased() == "https", let host = u.host, !host.isEmpty, u.user == nil,
              u.password == nil else { return false }
        return true
    }

    /// Where a request really goes when the end-to-end tests stand in for
    /// the internet: `https://host/path?query` becomes
    /// `<stub>/host/path?query`, on this Mac. Nil for an address that isn't
    /// allowed, or a stub that isn't on this Mac.
    public static func rewritten(_ address: String, stub: String) -> String? {
        guard allowed(address), let u = URLComponents(string: address), let host = u.host, let s = URLComponents(string: stub),
              s.scheme == "http", s.host == "127.0.0.1", let port = s.port else { return nil }
        let query = u.percentEncodedQuery.map { "?" + $0 } ?? ""
        return "http://127.0.0.1:\(port)/\(host)\(u.percentEncodedPath)\(query)"
    }

    /// Whether to follow a redirect to `to`: only to https. Under test only
    /// back to the stub, so that no test ever reaches the real internet.
    public static func mayRedirect(to: String, stub: String?) -> Bool {
        guard let stub = stub else { return allowed(to) }
        guard let s = URLComponents(string: stub), let t = URLComponents(string: to) else { return false }
        return t.scheme == "http" && t.host == "127.0.0.1" && t.port == s.port
    }
}
