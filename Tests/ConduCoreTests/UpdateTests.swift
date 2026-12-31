// The update feed's file and which version is the newer one.

import Foundation
import Testing
@testable import ConduCore

@Suite struct UpdateFeedTests {
    static let hash = String(repeating: "0a", count: 32)

    static func json(version: Any = "0.2.0", url: Any = "https://updates.example.com/Condu-0.2.0.zip", size: Any = 3_000_000,
                     sha256: Any = hash, signature: Any = "c2ln") -> Data {
        try! JSONSerialization.data(withJSONObject: ["version": version, "url": url, "size": size, "sha256": sha256, "signature": signature])
    }

    @Test func aWholeFeedIsRead() throws {
        let feed = try #require(UpdateFeed(json: Self.json()))
        #expect(feed.version == "0.2.0" && feed.size == 3_000_000 && feed.sha256 == Self.hash && feed.signature == Data("sig".utf8))
        #expect(String(decoding: feed.signed, as: UTF8.self) == "dev.condu.mac\n0.2.0\n3000000\n\(Self.hash)\n")
    }

    @Test(arguments: [
        json(version: "0.2-beta"), json(version: 2), json(url: "http://updates.example.com/a.zip"), json(url: "file:///tmp/a.zip"),
        json(size: 0), json(size: -1), json(size: UpdateFeed.mostBytes + 1), json(size: "big"),
        json(sha256: "0a"), json(sha256: String(repeating: "0A", count: 32)), json(sha256: String(repeating: "zz", count: 32)),
        json(signature: ""), json(signature: "not base64!"),
        Data("{\"version\": \"0.2.0\"}".utf8), Data("<html>Not found</html>".utf8), Data(),
        Data(count: UpdateFeed.mostFeedBytes + 1),
    ])
    func whatIsNoWholeFeedIsNotUsed(_ json: Data) {
        #expect(UpdateFeed(json: json) == nil)
    }

    @Test func aChangedVersionSizeOrHashIsAnotherSignedText() {
        let signed = UpdateFeed.signed(version: "0.2.0", size: 10, sha256: Self.hash)
        #expect(signed != UpdateFeed.signed(version: "0.2.1", size: 10, sha256: Self.hash))
        #expect(signed != UpdateFeed.signed(version: "0.2.0", size: 11, sha256: Self.hash))
        #expect(signed != UpdateFeed.signed(version: "0.2.0", size: 10, sha256: String(repeating: "0b", count: 32)))
        // The parts can't run into each other: "0.2" + "10" is not "0.21" + "0".
        #expect(UpdateFeed.signed(version: "0.2", size: 10, sha256: Self.hash) != UpdateFeed.signed(version: "0.21", size: 0, sha256: Self.hash))
    }
}

@Suite struct NewsTests {
    @Test func whatIsNewIsToldOnceAndOnlyToWhoHadAnOlderOne() {
        #expect(News.due(last: nil, used: true), "0.2.0 and before noted no version")
        #expect(!News.due(last: nil, used: false), "nothing is new to who has just got Condu")
        #expect(News.due(last: "0.2.9", used: true) && News.due(last: "0.2.9", used: false))
        #expect(!News.due(last: News.version, used: true) && !News.due(last: "99.0", used: true))
        // The lines of a version that isn't out yet would be told too early, and then not again.
        #expect(!Versions.isNewer(News.version, than: conduVersion))
    }
}

@Suite struct VersionTests {
    @Test func versionsAreComparedByTheirNumbers() {
        #expect(Versions.isNewer("0.2.0", than: "0.1.0") && Versions.isNewer("0.10.0", than: "0.9.9") && Versions.isNewer("1.0", than: "0.99.99"))
        #expect(Versions.isNewer("0.1.0.1", than: "0.1.0"))
        #expect(!Versions.isNewer("0.1.0", than: "0.1.0") && !Versions.isNewer("0.1", than: "0.1.0") && !Versions.isNewer("0.1.0", than: "0.2.0"))
    }

    @Test func whatIsNoVersionIsNeverNewer() {
        for odd in ["", "1..2", "1.2-beta", "v1.2", "1.2.", " 1.2", "1.2.3.4.5", "99999999999999999999", "-1.0", "١.٢"] {
            #expect(Versions.parts(odd) == nil, "\(odd)")
            #expect(!Versions.isNewer(odd, than: "0.1.0") && !Versions.isNewer("9.9.9", than: odd), "\(odd)")
        }
    }
}
