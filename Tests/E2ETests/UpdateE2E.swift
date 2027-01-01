// An update, end to end, with made-up pieces: a copy of the built app in the
// test's own folder is the "installed" one, the same app saying it is a later
// version is the update, a key made here signs it, and the stand-in for the
// internet hands both out. Nothing outside the test's folder is touched; the
// only program started is macOS' own unpacker, on the test's own archive.

import ConduCore
import CryptoKit
import Foundation
import Testing

@Suite struct UpdateE2E {
    static let feed = "https://updates.example.com/update.json"
    static let news = "en\tA made-up thing\tIt does something.\ntr\tUydurma bir şey\tBir şey yapar."

    let root = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath().appendingPathComponent("ce-up-\(UUID().uuidString.prefix(8).lowercased())")
    let makers = P256.Signing.PrivateKey()
    var installed: URL { root.appendingPathComponent("Applications/Condu.app") }

    static func start(_ tool: String, _ arguments: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = arguments
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw E2EError(description: "\(tool) \(arguments) ended with \(p.terminationStatus)") }
    }

    func version(of app: URL) -> String? {
        NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }

    /// Puts the installed copy in place and gives the package of its "next version".
    func package(_ version: String) throws -> Data {
        let fm = FileManager.default, made = root.appendingPathComponent("made/Condu.app")
        try fm.createDirectory(at: installed.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.createDirectory(at: made.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.copyItem(at: Condu.bundle, to: installed)
        try fm.copyItem(at: Condu.bundle, to: made)
        let plist = made.appendingPathComponent("Contents/Info.plist")
        let info = try #require(NSMutableDictionary(contentsOf: plist))
        info["CFBundleShortVersionString"] = version
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: plist)
        // Its seal is broken by that: sealed anew, as a build without a certificate is.
        try Self.start("/usr/bin/codesign", ["--force", "--sign", "-", made.path])
        let zip = root.appendingPathComponent("Condu.zip")
        try Self.start("/usr/bin/ditto", ["-c", "-k", "--keepParent", made.path, zip.path])
        return try Data(contentsOf: zip)
    }

    func feed(_ version: String, _ package: Data, signer: P256.Signing.PrivateKey) throws -> String {
        let hash = SHA256.hash(data: package).map { String(format: "%02x", $0) }.joined()
        let signature = try signer.signature(for: UpdateFeed.signed(version: version, size: package.count, sha256: hash))
        let json = try JSONSerialization.data(withJSONObject: [
            "version": version, "url": "https://updates.example.com/Condu.zip", "size": package.count, "sha256": hash,
            "signature": signature.derRepresentation.base64EncodedString(),
            "news": Self.news, "newsSignature": signer.signature(for: UpdateFeed.signedNews(version: version, news: Self.news)).derRepresentation.base64EncodedString(),
        ])
        return String(decoding: json, as: UTF8.self)
    }

    /// The installed copy, started with the test's key and a feed signed by `signer`.
    func condu(_ stub: StubServer, _ package: Data, signer: P256.Signing.PrivateKey) throws -> Condu {
        let feed = try feed("99.0.0", package, signer: signer)
        stub.answer { r in
            guard r.host == "updates.example.com" else { return .notFound }
            return r.path == "/update.json" ? .text(feed) : r.path == "/Condu.zip" ? .bytes(package, type: "application/zip") : .notFound
        }
        return try Condu(config: "[update]\nfeed = \"\(Self.feed)\"\n",
                         env: ["CONDU_NET": stub.address, "CONDU_UPDATE_KEY": makers.publicKey.derRepresentation.base64EncodedString()],
                         bundle: installed)
    }

    @Test func aSignedUpdateTakesTheAppsPlaceAndItStartsAgain() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let stub = try StubServer()
        defer { stub.stop() }
        let package = try package("99.0.0")
        let app = try condu(stub, package, signer: makers)
        #expect(stub.requests.isEmpty, "nothing is asked until the user says so: looking is switched off")
        try app.send("service", ["settingsAction": "update"])
        #expect(try app.wait { ($0["update"] as? String)?.hasPrefix("out") == true })
        #expect(try app.state().dict("popup").string("title") == "Condu 99.0.0 is out")
        #expect(stub.requests.map(\.path) == ["/update.json"], "looking fetches the small file, not the package")
        #expect(version(of: installed) == conduVersion)

        // A click on the popup shows what it brings; still nothing is fetched until the button there is pressed.
        let page = try app.click("popup").dict("page")
        #expect(page.string("page") == "update" && page["brings"] as? [String] == ["A made-up thing"])
        #expect(stub.requests.map(\.path) == ["/update.json"])
        try app.send("click", ["action": "update.install"])
        try app.takeOver()
        #expect(version(of: installed) == "99.0.0")
        #expect(try FileManager.default.contentsOfDirectory(atPath: installed.deletingLastPathComponent().path) == ["Condu.app"])
        #expect(try app.state().string("dataDir") == app.data.path, "the new one goes on with the same data")
        #expect(stub.requests.map(\.path) == ["/update.json", "/Condu.zip"])
        #expect(try app.state()["popup"] == nil, "the same lines aren't told twice: inside it is the version that ran before")
    }

    @Test func aNewerConduIsToldOnceUnlessTheUserAsks() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let stub = try StubServer()
        defer { stub.stop() }
        let app = try condu(stub, try package("99.0.0"), signer: makers)
        func looks(_ args: [String: Any]) throws -> [String: Any]? {
            let before = stub.requests.count
            try app.send("service", args)
            #expect(try app.wait { ($0["update"] as? String)?.hasPrefix("out") == true && stub.requests.count > before })
            return try app.state()["popup"] as? [String: Any]
        }
        #expect(try looks(["looksByItself": true])?["title"] as? String == "Condu 99.0.0 is out")
        // Seen, and left for later. (The pointer comes and goes.)
        try app.click("popup")
        try app.send("close")
        try app.restart()
        #expect(try looks(["looksByItself": true]) == nil, "the next day, and after another start")
        #expect(version(of: installed) == conduVersion)
    }

    @Test func afterAnUpdateWhatIsNewIsToldOnceAndAClickLeadsThere() throws {
        // What 0.2.0 left behind: the tab, and no version.
        let app = try Condu(config: "[island]\nhover_delay_ms = 20\n", files: ["state.json": "{\n  \"tab\" : \"todo\"\n}"])
        #expect(try app.state().dict("popup").string("title") == "Condu \(conduVersion) is installed")
        #expect(try app.panel("notifications")["own"] as? Int == 0)
        // The pointer rests on it first, as a person's does.
        try app.send("hover", ["inside": true])
        Thread.sleep(forTimeInterval: 0.3)
        #expect(try app.state()["open"] as? Bool == false)
        #expect(try app.click("popup")["popup"] == nil)
        #expect(try app.send("settings").string("page") == "about")
        try app.send("settings", ["open": false])
        try app.send("service", ["settingsAction": "changes"])
        #expect(try app.opened() == ["https://github.com/enesonmez/condu/releases"])
        try app.restart()
        #expect(try app.state()["popup"] == nil)
        #expect(try app.state().string("tab") == "todo", "and the tab is still remembered")
    }

    @Test func whoHasJustGotConduIsGreetedUntilTheTabsAreChosen() throws {
        let app = try Condu(config: "[island]\nhover_delay_ms = 20\n", first: true)
        #expect(try app.state().dict("popup").string("title") == "Condu is here", "and told of no news")
        #expect(try app.panel("notifications")["own"] as? Int == 0)
        // The pointer comes, as it is asked to.
        try app.send("hover", ["inside": true])
        #expect(try app.wait { $0["open"] as? Bool == true })
        #expect(try app.state().dict("page").string("page") == "first")
        #expect(try app.state()["tabs"] as? [String] == PanelID.standard.map(\.rawValue), "every tab is on")
        try app.send("finish")
        let after = try app.click("first.tab:screentime")
        #expect((after["tabs"] as? [String])?.contains("screentime") == false && after["page"] != nil)
        // It goes before OK, and Condu is even started anew: the page waits, and what was switched off stays off.
        try app.send("close")
        try app.restart()
        #expect(try app.state().dict("popup").string("title") == "Condu is here")
        #expect(try app.click("popup").dict("page").string("page") == "first")
        #expect(try app.state()["tabs"] as? [String] == PanelID.standard.map(\.rawValue).filter { $0 != "screentime" })
        let chosen = try app.click("first.done")
        #expect(chosen["page"] == nil && chosen["open"] as? Bool == true)
        try app.send("close")
        try app.restart()
        #expect(try app.state()["popup"] == nil)
        #expect(try app.send("open")["page"] == nil)
    }

    @Test func anOlderConduThatStartsThisOneCountsAsUsed() throws {
        // It passes its number on as it restarts; its data may say nothing yet.
        let app = try Condu(args: ["--replaces", "1"], first: true)
        #expect(try app.state().dict("popup").string("body") == "Click to see what's new")
    }

    @Test func anUpdateSignedBySomebodyElseIsNotEvenFetched() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let stub = try StubServer()
        defer { stub.stop() }
        let app = try condu(stub, try package("99.0.0"), signer: P256.Signing.PrivateKey())
        try app.send("service", ["settingsAction": "update"])
        #expect(try app.wait { ($0["update"] as? String)?.contains("notOurs") == true })
        // A second press looks again; it installs nothing.
        try app.send("service", ["settingsAction": "update"])
        #expect(try app.wait { ($0["update"] as? String)?.contains("notOurs") == true })
        #expect(stub.requests.allSatisfy { $0.path == "/update.json" })
        #expect(version(of: installed) == conduVersion && app.isRunning)
    }
}
