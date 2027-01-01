// Updates. Looks whether a newer Condu is out and, only on the user's click,
// fetches it, makes sure it is the makers' own, and puts it in this one's
// place. Why it is built this way is in docs/adr/0009.
//
// What has to hold before anything is changed, in order, and what each
// check stops, is in SECURITY.md, "Updates". In short: the feed is signed
// with the makers' key, whose public half is in the program (`Updater.key`);
// the package is the one the feed names by size and hash; the app in it has a
// whole seal, Condu's id and that version, also once it lies beside this
// one. Then the two change places in one step and Condu starts again. A step
// that fails leaves everything as it was.
//
// With no key or no address (`[update] feed`) nothing here ever runs.

import ConduCore
import CryptoKit
import Foundation
import Security

public final class Updater {
    /// The public half of the key updates are signed with, as `scripts/update-key.sh` prints it. Empty: no updates.
    public static let key = "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEtKMTzJa60UAG6f5OAbW7kpqWK+GfAWSLmdODjI1ckRHFhaVdCvplIKnRZ3z6uUxWnEghsduZHBzmN1FjTwk89Q=="

    public enum Why: Equatable {
        /// The address didn't answer, or the package didn't arrive whole.
        case noAnswer
        /// Not signed by the makers, or not the app the feed names.
        case notOurs
        /// This app lies where it can't be replaced.
        case cantReplace
        /// It was the makers' own, and could not be unpacked or put in place (a full disk, say).
        case notPut
    }

    public enum State: Equatable {
        case unknown, looking, newest
        case out(UpdateFeed)
        case installing(UpdateFeed)
        case failed(Why)
    }

    public private(set) var state = State.unknown { didSet { if state != oldValue { changed?() } } }
    /// The newer Condu that was found last: what `install` fetches, also once more after it failed.
    public private(set) var found: UpdateFeed?
    /// Told on the main thread.
    public var changed: (() -> Void)?

    private let services: Services
    private let gate: FileGate
    private let key: String
    private let running: String
    private let bundle: URL

    public init(services: Services, gate: FileGate, key: String = Updater.key, running: String = conduVersion,
                bundle: URL = Bundle.main.bundleURL) {
        (self.services, self.gate, self.key, self.running, self.bundle) = (services, gate, key, running, bundle)
    }

    /// Whether there is anything to ask: a key in the program and an address in the settings.
    public func canLook(_ feed: String) -> Bool { !key.isEmpty && NetRules.allowed(feed) }

    /// Asks the feed whether a newer Condu is out. Changes nothing.
    public func look(at feed: String) {
        guard canLook(feed), state != .looking, !isInstalling else { return }
        state = .looking
        let net = services.net, work = services.work, (key, running) = (self.key, self.running)
        work.run {
            var found = State.failed(.noAnswer)
            if let json = net.bytes(feed, most: UpdateFeed.mostFeedBytes) {
                if var f = UpdateFeed(json: json), Updater.isSigned(f, key: key) {
                    // (Lines that somebody else wrote aren't shown. The update itself is the makers' own all the same.)
                    if !Updater.isSigned(f.signedNews, f.newsSignature, key: key) { f.news = "" }
                    found = Versions.isNewer(f.version, than: running) ? .out(f) : .newest
                } else {
                    found = .failed(.notOurs)
                }
            }
            work.main {
                if case .out(let f) = found { self.found = f } else if found == .newest { self.found = nil }
                self.state = found
            }
        }
    }

    private var isInstalling: Bool { if case .installing = state { return true } else { return false } }

    /// Fetches the update that is out and puts it in place; `restart` is called when it is there. Only from a click.
    public func install(restart: @escaping () -> Void) {
        guard let feed = found, !isInstalling else { return }
        guard Updater.canReplace(bundle) else {
            state = .failed(.cantReplace)
            return
        }
        state = .installing(feed)
        let net = services.net, runner = services.runner, work = services.work, (gate, bundle) = (self.gate, self.bundle)
        work.inTurn {
            let why = Updater.fetchAndPut(feed, inPlaceOf: bundle, net: net, runner: runner, gate: gate)
            work.main {
                guard let why = why else { return restart() }
                self.state = .failed(why)
            }
        }
    }

    // MARK: The steps (static: each takes what it needs, so each can be tried alone)

    /// Whether the feed's file was signed with the key whose public half is `key`.
    static func isSigned(_ feed: UpdateFeed, key: String) -> Bool { isSigned(feed.signed, feed.signature, key: key) }

    static func isSigned(_ said: Data, _ signature: Data, key: String) -> Bool {
        guard let der = Data(base64Encoded: key), let ours = try? P256.Signing.PublicKey(derRepresentation: der),
              let signature = try? P256.Signing.ECDSASignature(derRepresentation: signature) else { return false }
        return ours.isValidSignature(signature, for: said)
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Whether the app at `bundle` can be replaced by this user without a password, and is where it seems to be
    /// (macOS runs an app straight from a download out of a hidden, read-only copy).
    static func canReplace(_ bundle: URL) -> Bool {
        bundle.pathExtension == "app" && !bundle.path.contains("/AppTranslocation/")
            && FileManager.default.isWritableFile(atPath: bundle.deletingLastPathComponent().path)
            && FileManager.default.isWritableFile(atPath: bundle.path)
    }

    /// Steps 3 to 5 and the swap. Nil when the new app is in place; otherwise why not, with nothing changed.
    static func fetchAndPut(_ feed: UpdateFeed, inPlaceOf bundle: URL, net: NetSource, runner: Runner, gate: FileGate) -> Why? {
        guard let package = net.bytes(feed.url, most: feed.size) else { return .noAnswer }
        guard package.count == feed.size, sha256(package) == feed.sha256 else { return .notOurs }
        guard let work = try? gate.workFolder() else { return .notPut }
        defer { try? gate.remove(work) }
        let zip = work.appendingPathComponent("update.zip"), out = work.appendingPathComponent("out", isDirectory: true)
        guard (try? gate.write(package, to: zip)) != nil, (try? gate.makeDirectory(out)) != nil,
              runner.run(.ditto, ["-x", "-k", zip.path, out.path], in: work, timeout: 120, stop: nil)?.worked == true else { return .notPut }
        let app = out.appendingPathComponent("Condu.app", isDirectory: true)
        // (A folder of that name, not a link to an app that lies elsewhere: the link would be put in place.)
        guard (try? app.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false,
              isWhole(app, version: feed.version) else { return .notOurs }
        guard runsHere(app) else { return .notPut }
        return put(app, inPlaceOf: bundle, version: feed.version, gate: gate) ? nil : .notPut
    }

    /// Whether `app` is a Condu of `version` whose seal holds: every file as it was signed, nothing added.
    static func isWhole(_ app: URL, version: String) -> Bool {
        var code: SecStaticCode?, wanted: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let found = code,
              SecRequirementCreateWithString("identifier \"\(FileGate.bundleID)\"" as CFString, [], &wanted) == errSecSuccess,
              SecStaticCodeCheckValidity(found, SecCSFlags(rawValue: kSecCSCheckNestedCode | kSecCSStrictValidate), wanted) == errSecSuccess,
              let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")) else { return false }
        return info["CFBundleIdentifier"] as? String == FileGate.bundleID && info["CFBundleShortVersionString"] as? String == version
    }

    /// Whether this Mac's macOS is new enough for `app`: one that isn't would take the place of a Condu that
    /// works, and not start.
    static func runsHere(_ app: URL) -> Bool {
        guard let needs = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["LSMinimumSystemVersion"] as? String
        else { return true }
        let has = ProcessInfo.processInfo.operatingSystemVersion
        return !Versions.isNewer(needs, than: "\(has.majorVersion).\(has.minorVersion).\(has.patchVersion)")
    }

    /// Puts `app` where `bundle` is: copied beside it, looked at again there, then the two change places.
    static func put(_ app: URL, inPlaceOf bundle: URL, version: String, gate: FileGate) -> Bool {
        let new = URL(fileURLWithPath: bundle.path + ".new")
        gate.grantOwnBundle(bundle)
        defer { gate.grantOwnBundle(nil) }
        // Whatever lies under that name in the end goes: the copy when a step failed, the old app when all went
        // well (the app that runs goes on running from it until it quits), what a cut-short attempt left.
        defer { try? gate.remove(new) }
        do {
            try gate.remove(new)
            try gate.copy(app, to: new)
            guard isWhole(new, version: version) else { return false }
            try gate.swap(new, bundle)
            return true
        } catch {
            return false
        }
    }
}
