// Updates. Looks whether a newer Condu is out and, only on the user's click,
// fetches it, makes sure it is the makers' own, and puts it in this one's
// place. Why it is built this way is in docs/adr/0009.
//
// What has to hold before anything is changed:
//   1. the feed's file is signed with the makers' key (ECDSA P-256 over
//      `UpdateFeed.signed`); the key's public half is in the program
//      (`Updater.key`), never in config.toml or in the feed;
//   2. its version is newer than this one: an old package, however well
//      signed, is not taken;
//   3. the package has the size and the SHA-256 the signed feed names;
//   4. unpacked (by macOS' `ditto`, in a work folder of Condu's own that only
//      the user can enter), it is an app whose seal is whole, with Condu's id
//      and the feed's version;
//   5. copied beside this app, it is looked at again where it then lies.
// Then this app is moved aside, the new one into its place, and Condu
// starts again. A step that fails leaves everything as it was.
//
// With no key or no address (`[update] feed`) nothing here ever runs; both
// are empty until the project has a place to publish from.

import ConduCore
import CryptoKit
import Foundation
import Security

public final class Updater {
    /// The public half of the key updates are signed with, as `scripts/update-key.sh` prints it. Empty: no updates.
    public static let key = ""

    public enum Why: Equatable {
        /// The address didn't answer, or the package didn't arrive whole.
        case noAnswer
        /// Not signed by the makers, or not the app the feed names.
        case notOurs
        /// This app lies where it can't be replaced.
        case cantReplace
    }

    public enum State: Equatable {
        case unknown, looking, newest
        case out(UpdateFeed)
        case installing(UpdateFeed)
        case failed(Why)
    }

    public private(set) var state = State.unknown { didSet { if state != oldValue { changed?() } } }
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
                if let f = UpdateFeed(json: json), Updater.isSigned(f, key: key) {
                    found = Versions.isNewer(f.version, than: running) ? .out(f) : .newest
                } else {
                    found = .failed(.notOurs)
                }
            }
            work.main { self.state = found }
        }
    }

    private var isInstalling: Bool { if case .installing = state { return true } else { return false } }

    /// Fetches the update that is out and puts it in place; `restart` is called when it is there. Only from a click.
    public func install(restart: @escaping () -> Void) {
        guard case .out(let feed) = state else { return }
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
    static func isSigned(_ feed: UpdateFeed, key: String) -> Bool {
        guard let der = Data(base64Encoded: key), let ours = try? P256.Signing.PublicKey(derRepresentation: der),
              let signature = try? P256.Signing.ECDSASignature(derRepresentation: feed.signature) else { return false }
        return ours.isValidSignature(signature, for: feed.signed)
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
        guard let work = try? gate.workFolder() else { return .noAnswer }
        defer { try? gate.remove(work) }
        let zip = work.appendingPathComponent("update.zip"), out = work.appendingPathComponent("out", isDirectory: true)
        guard (try? gate.write(package, to: zip)) != nil, (try? gate.makeDirectory(out)) != nil,
              runner.run(.ditto, ["-x", "-k", zip.path, out.path], in: work, timeout: 120, stop: nil)?.worked == true else { return .noAnswer }
        let app = out.appendingPathComponent("Condu.app", isDirectory: true)
        guard isWhole(app, version: feed.version) else { return .notOurs }
        return put(app, inPlaceOf: bundle, version: feed.version, gate: gate) ? nil : .cantReplace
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

    /// Puts `app` where `bundle` is: copied beside it, looked at again there, then the two change places.
    static func put(_ app: URL, inPlaceOf bundle: URL, version: String, gate: FileGate) -> Bool {
        let new = URL(fileURLWithPath: bundle.path + ".new"), old = URL(fileURLWithPath: bundle.path + ".old")
        gate.grantOwnBundle(bundle)
        defer { gate.grantOwnBundle(nil) }
        do {
            // (What an attempt that was cut short left behind.)
            try gate.remove(new)
            try gate.remove(old)
            try gate.copy(app, to: new)
            guard isWhole(new, version: version) else {
                try? gate.remove(new)
                return false
            }
            try gate.move(bundle, to: old)
            do { try gate.move(new, to: bundle) } catch {
                try? gate.move(old, to: bundle)
                try? gate.remove(new)
                return false
            }
            // The app that runs goes on running from it until it quits.
            try? gate.remove(old)
            return true
        } catch {
            try? gate.remove(new)
            return false
        }
    }
}
