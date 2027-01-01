// The updater: what it takes for a newer Condu, and that only the makers' own app ever takes this one's place.
// The apps here are tiny made-up ones in the test's own folder; macOS' own `ditto` unpacks them for real.

import CryptoKit
import Foundation
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct UpdaterTests {
    let host = FakeHost()
    let makers = P256.Signing.PrivateKey()
    var key: String { makers.publicKey.derRepresentation.base64EncodedString() }
    static let address = "https://updates.example.com/update.json", package = "https://updates.example.com/Condu.zip"

    /// The feed's file for a package, signed by `signer`.
    func feed(_ version: String, package: Data = Data("zip".utf8), signer: P256.Signing.PrivateKey? = nil, claims: String? = nil) throws -> Data {
        let hash = Updater.sha256(package)
        let signature = try (signer ?? makers).signature(for: UpdateFeed.signed(version: version, size: package.count, sha256: hash))
        return try JSONSerialization.data(withJSONObject: [
            "version": claims ?? version, "url": Self.package, "size": package.count, "sha256": hash,
            "signature": signature.derRepresentation.base64EncodedString(),
        ])
    }

    func updater(running: String = "1.0.0", key: String? = nil, bundle: URL? = nil) -> Updater {
        Updater(services: host.services, gate: host.gate, key: key ?? self.key, running: running,
                bundle: bundle ?? host.root.appendingPathComponent("Applications/Condu.app"))
    }

    @discardableResult
    static func start(_ tool: String, _ arguments: [String], env: [String: String] = [:], in folder: URL? = nil) throws -> Data {
        let p = Process(), said = Pipe()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = arguments
        p.currentDirectoryURL = folder
        p.environment = ProcessInfo.processInfo.environment.merging(env) { $1 }
        p.standardOutput = said
        p.standardError = FileHandle.nullDevice
        try p.run()
        let output = said.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        try #require(p.terminationStatus == 0, "\(tool) \(arguments)")
        return output
    }

    /// A tiny app in `folder`, sealed as a build without a certificate is.
    @discardableResult
    func app(in folder: String, version: String, id: String = FileGate.bundleID, seal: Bool = true, needs macOS: String? = nil) throws -> URL {
        let app = host.root.appendingPathComponent("\(folder)/Condu.app"), fm = FileManager.default
        try fm.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
        try fm.copyItem(atPath: "/usr/bin/true", toPath: app.appendingPathComponent("Contents/MacOS/Condu").path)
        var info: [String: Any] = ["CFBundleIdentifier": id, "CFBundleShortVersionString": version, "CFBundleExecutable": "Condu",
                                   "CFBundlePackageType": "APPL"]
        info["LSMinimumSystemVersion"] = macOS
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: app.appendingPathComponent("Contents/Info.plist"))
        if seal { try Self.start("/usr/bin/codesign", ["--force", "--sign", "-", app.path]) }
        return app
    }

    func zipped(_ app: URL) throws -> Data {
        let zip = host.root.appendingPathComponent("\(UUID().uuidString).zip")
        try Self.start("/usr/bin/ditto", ["-c", "-k", "--keepParent", app.path, zip.path])
        return try Data(contentsOf: zip)
    }

    func version(of app: URL) -> String? {
        NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }

    /// The steps after the click, away from the main thread as in the app (a program is never started there).
    func fetchAndPut(_ feed: UpdateFeed, inPlaceOf bundle: URL, package: Data?) -> Updater.Why? {
        let net = FakeNet(), gate = host.gate
        net.answers = { $0 == feed.url ? package : nil }
        var why: Updater.Why?
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            why = Updater.fetchAndPut(feed, inPlaceOf: bundle, net: net, runner: MacRunner(), gate: gate)
            done.signal()
        }
        done.wait()
        return why
    }

    @Test func onlyAFeedSignedWithTheMakersKeyCounts() throws {
        let ours = try #require(UpdateFeed(json: try feed("2.0.0")))
        #expect(Updater.isSigned(ours, key: key))
        let another = try #require(UpdateFeed(json: try feed("2.0.0", signer: P256.Signing.PrivateKey())))
        #expect(!Updater.isSigned(another, key: key))
        // Signed for 2.0.0, changed to say 9.0.0 afterwards.
        let changed = try #require(UpdateFeed(json: try feed("2.0.0", claims: "9.0.0")))
        #expect(!Updater.isSigned(changed, key: key))
        for noKey in ["", "not a key", Data("too short".utf8).base64EncodedString()] { #expect(!Updater.isSigned(ours, key: noKey), "\(noKey)") }
    }

    /// The scripts say in sh what `UpdateFeed` and `isSigned` say in Swift. On a keychain file of the test's own, never the user's.
    @Test func whatTheScriptsSignIsWhatTheAppAccepts() throws {
        let scripts = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../scripts").standardizedFileURL
        let ring = host.root.appendingPathComponent("made up.keychain").path, zip = host.root.appendingPathComponent("made up.zip")
        try Self.start("/usr/bin/security", ["create-keychain", "-p", "made up", ring])
        defer { try? Self.start("/usr/bin/security", ["delete-keychain", ring]) }
        func script(_ name: String, _ arguments: [String] = []) throws -> Data {
            try Self.start("/bin/sh", [scripts.appendingPathComponent(name).path] + arguments, env: ["CONDU_KEYCHAIN": ring])
        }
        func printedKey() throws -> String {
            let said = String(decoding: try script("update-key.sh"), as: UTF8.self)
            return try #require(said.components(separatedBy: "public static let key = \"").last?.components(separatedBy: "\"").first)
        }
        let key = try printedKey()
        #expect(try printedKey() == key, "a second run makes no other key")
        try Data("a package".utf8).write(to: zip)
        let feed = try #require(UpdateFeed(json: try script("sign-update.sh", [zip.path, "2.0.0", Self.package])))
        #expect(Updater.isSigned(feed, key: key))
        #expect(!Updater.isSigned(feed, key: self.key))
        #expect(feed.version == "2.0.0" && feed.url == Self.package && feed.size == 9 && feed.sha256 == Updater.sha256(Data("a package".utf8)))
        #expect(feed.news.isEmpty)
        // And with what News says now, in every language: as scripts/package.sh hands it on.
        let said = try Self.start("/usr/bin/env", ["python3", scripts.appendingPathComponent("update-news.py").path, News.version])
        let brings = String(decoding: said, as: UTF8.self).trimmingCharacters(in: .newlines)
        let json = try script("sign-update.sh", [zip.path, "2.0.0", Self.package, brings]), told = try #require(UpdateFeed(json: json))
        #expect(Updater.isSigned(told, key: key) && Updater.isSigned(told.signedNews, told.newsSignature, key: key))
        #expect(told.brings(.en).map(\.title) == News.rows.prefix(UpdateFeed.mostBrought).map(\.label))
        for lang in Lang.allCases where lang != .en { #expect(told.brings(lang).count == 3 && told.brings(lang)[0].title != told.brings(.en)[0].title, "\(lang)") }
    }

    /// Run by scripts/package.sh on what it just made: with this source's own key, all the way to an installed app.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CONDU_FEED"] != nil, "only scripts/package.sh has a feed to show"))
    func theFeedJustMadeIsOneThisConduTakes() throws {
        let env = ProcessInfo.processInfo.environment
        let feed = try #require(UpdateFeed(json: try Data(contentsOf: URL(fileURLWithPath: env["CONDU_FEED"] ?? ""))))
        let package = try Data(contentsOf: URL(fileURLWithPath: env["CONDU_PACKAGE"] ?? ""))
        #expect(feed.version == conduVersion && Updater.isSigned(feed, key: Updater.key))
        #expect(feed.news.isEmpty || Updater.isSigned(feed.signedNews, feed.newsSignature, key: Updater.key))
        let installed = try app(in: "Applications", version: "0.0.1")
        #expect(fetchAndPut(feed, inPlaceOf: installed, package: package) == nil)
        #expect(version(of: installed) == conduVersion)
    }

    @Test func lookingTellsWhatIsOutAndTakesNothingOlder() throws {
        let net = host.fakeNet()
        let u = updater()
        var told = 0
        u.changed = { told += 1 }
        func look(_ answer: Data?) -> Updater.State {
            net.answers = { $0 == Self.address ? answer : nil }
            u.look(at: Self.address)
            return u.state
        }
        guard case .out(let found) = look(try feed("1.2.0")) else { Issue.record("a newer one, signed: \(u.state)"); return }
        #expect(found.version == "1.2.0" && told == 2, "looking, then what was found")
        #expect(look(try feed("1.0.0")) == .newest)
        #expect(look(try feed("0.9.0")) == .newest, "an old one is not taken, however well signed")
        #expect(look(try feed("1.2.0", signer: P256.Signing.PrivateKey())) == .failed(.notOurs))
        #expect(look(Data("<html>Sign in</html>".utf8)) == .failed(.notOurs))
        #expect(look(nil) == .failed(.noAnswer))
        #expect(net.asked.allSatisfy { $0 == Self.address }, "looking fetches the small file only, never the package")
    }

    @Test func linesThatTheMakersDidNotSignAreNotShown() throws {
        func look(news: String, signer: P256.Signing.PrivateKey, signed: String? = nil) throws -> Updater {
            var json = try #require(JSONSerialization.jsonObject(with: try feed("2.0.0")) as? [String: Any])
            json["news"] = news
            json["newsSignature"] = try signer.signature(for: UpdateFeed.signedNews(version: "2.0.0", news: signed ?? news)).derRepresentation.base64EncodedString()
            let data = try JSONSerialization.data(withJSONObject: json)
            host.fakeNet { _ in data }
            let u = updater()
            u.look(at: Self.address)
            return u
        }
        #expect(try look(news: "en\tA\tB", signer: makers).found?.brings(.en).map(\.title) == ["A"])
        for bad in [try look(news: "en\tA\tB", signer: P256.Signing.PrivateKey()), try look(news: "en\tA\tB", signer: makers, signed: "en\tA\tC")] {
            #expect(bad.found?.version == "2.0.0" && bad.found?.brings(.en).isEmpty == true, "the update itself is the makers' own")
        }
    }

    @Test func nothingIsAskedWithoutAKeyOrAnAddress() throws {
        let net = host.fakeNet { _ in Data("{}".utf8) }
        for (key, address) in [("", Self.address), (self.key, ""), (self.key, "http://updates.example.com/update.json")] {
            let u = updater(key: key)
            #expect(!u.canLook(address))
            u.look(at: address)
            #expect(u.state == .unknown)
        }
        #expect(net.asked.isEmpty)
    }

    @Test func aSignedUpdateTakesThisAppsPlace() throws {
        let installed = try app(in: "Applications", version: "1.0.0")
        let package = try zipped(try app(in: "made", version: "2.0.0"))
        let feed = try #require(UpdateFeed(json: try feed("2.0.0", package: package)))
        #expect(fetchAndPut(feed, inPlaceOf: installed, package: package) == nil)
        #expect(version(of: installed) == "2.0.0" && Updater.isWhole(installed, version: "2.0.0"))
        let left = try FileManager.default.contentsOfDirectory(atPath: installed.deletingLastPathComponent().path)
        #expect(left == ["Condu.app"], "nothing lies beside it afterwards")
        // And a copy that a cut-short attempt left beside it is no obstacle the next time.
        let again = try zipped(try app(in: "later", version: "3.0.0"))
        try FileManager.default.copyItem(at: installed, to: URL(fileURLWithPath: installed.path + ".new"))
        #expect(fetchAndPut(try #require(UpdateFeed(json: try self.feed("3.0.0", package: again))), inPlaceOf: installed, package: again) == nil)
        #expect(version(of: installed) == "3.0.0")
        #expect(try FileManager.default.contentsOfDirectory(atPath: installed.deletingLastPathComponent().path) == ["Condu.app"])
        #expect(!host.gate.allows(installed.appendingPathComponent("Contents/Info.plist")), "its own app is closed to it again")
        #expect((try FileManager.default.contentsOfDirectory(atPath: host.gate.tempDir.path)).isEmpty, "the work folder is gone")
    }

    @Test func whatIsNotTheMakersAppChangesNothing() throws {
        let installed = try app(in: "Applications", version: "1.0.0")
        let good = try zipped(try app(in: "good", version: "2.0.0"))
        func tried(_ package: Data?, saying version: String = "2.0.0", fetched: Data? = nil) throws -> Updater.Why? {
            let feed = try #require(UpdateFeed(json: try feed(version, package: package ?? good)))
            let why = fetchAndPut(feed, inPlaceOf: installed, package: fetched ?? package)
            #expect(self.version(of: installed) == "1.0.0" && Updater.isWhole(installed, version: "1.0.0"))
            #expect(try FileManager.default.contentsOfDirectory(atPath: installed.deletingLastPathComponent().path) == ["Condu.app"])
            return why
        }
        // Another package than the one the feed was signed for.
        #expect(try tried(nil, fetched: Data(good.reversed())) == .notOurs)
        #expect(try tried(nil, fetched: good + Data([0])) == .noAnswer, "longer than the feed says: not even taken")
        // No package at all, and one that is no archive.
        #expect(fetchAndPut(try #require(UpdateFeed(json: try feed("2.0.0", package: good))), inPlaceOf: installed, package: nil) == .noAnswer)
        #expect(try tried(Data("not an archive".utf8)) == .notPut)
        // An app changed after it was sealed, one that was never sealed, another app, and another version than the feed names.
        let changed = try app(in: "changed", version: "2.0.0")
        try Data("added".utf8).write(to: changed.appendingPathComponent("Contents/extra.txt"))
        #expect(try tried(try zipped(changed)) == .notOurs)
        #expect(try tried(try zipped(try app(in: "unsealed", version: "2.0.0", seal: false))) == .notOurs)
        #expect(try tried(try zipped(try app(in: "other", version: "2.0.0", id: "com.example.other"))) == .notOurs)
        #expect(try tried(try zipped(try app(in: "older", version: "1.5.0"))) == .notOurs)
        // The makers' own, but for a macOS this Mac doesn't have: it would take the place of one that works and not start.
        #expect(try tried(try zipped(try app(in: "later", version: "2.0.0", needs: "99.0"))) == .notPut)
        // A link called Condu.app, to a sealed app elsewhere: the link would be put in place, not an app.
        let linked = host.root.appendingPathComponent("linked")
        try FileManager.default.createDirectory(at: linked, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: linked.appendingPathComponent("Condu.app").path,
                                                   withDestinationPath: host.root.appendingPathComponent("good/Condu.app").path)
        let zip = host.root.appendingPathComponent("linked.zip")
        try Self.start("/usr/bin/zip", ["-q", "-y", zip.path, "Condu.app"], in: linked)
        #expect(try tried(try Data(contentsOf: zip)) == .notOurs)
    }

    /// Between the look at it in the work folder and the change of places it is copied: that copy is looked at again.
    @Test func whatIsNotWholeOnceItLiesBesideTheAppIsNotPutInItsPlace() throws {
        let installed = try app(in: "Applications", version: "1.0.0"), new = try app(in: "made", version: "2.0.0")
        #expect(Updater.isWhole(new, version: "2.0.0"))
        try Data("added".utf8).write(to: new.appendingPathComponent("Contents/extra.txt"))
        #expect(!Updater.put(new, inPlaceOf: installed, version: "2.0.0", gate: host.gate))
        #expect(version(of: installed) == "1.0.0" && Updater.isWhole(installed, version: "1.0.0"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: installed.deletingLastPathComponent().path) == ["Condu.app"])
    }

    @Test func anAppThatCantBeReplacedIsLeftAlone() throws {
        let installed = try app(in: "Applications", version: "1.0.0")
        let folder = installed.deletingLastPathComponent().path, fm = FileManager.default
        #expect(Updater.canReplace(installed))
        #expect(!Updater.canReplace(URL(fileURLWithPath: "/private/var/folders/zz/AppTranslocation/1234/d/Condu.app")))
        #expect(!Updater.canReplace(installed.appendingPathComponent("Contents/MacOS/Condu")))
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        #expect(!Updater.canReplace(installed))
        // And the click then fetches nothing.
        let net = host.fakeNet()
        net.answers = { $0 == Self.address ? try? self.feed("2.0.0") : nil }
        let u = updater(bundle: installed)
        u.look(at: Self.address)
        var restarted = false
        u.install { restarted = true }
        #expect(u.state == .failed(.cantReplace) && !restarted && net.asked == [Self.address])
    }
}
