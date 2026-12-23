// The key to what Condu seals. How macOS itself answers is tried on a
// Keychain file made for the test and thrown away after it: the user's login
// Keychain is never touched, and nothing here may bring up macOS' question.

import AppKit
import Security
import Testing
@testable import ConduCore
@testable import ConduKit

extension FakeHost {
    /// A key that a test may lock; sealing itself is real, with a key file in the test's folder.
    @discardableResult
    func fakeSeal(locked: Bool = false) -> ScriptedSeal {
        let s = ScriptedSeal(gate: gate, locked: locked)
        services.slots["seal"] = s as Sealer
        return s
    }
}

/// A Keychain of the test's own. macOS guards the items of a Keychain in
/// ~/Library/Keychains more closely than those of any other file (only there
/// are they tied to one build, and only there does changing an item's name
/// bring up the question), so this one lies in such a folder of a home made
/// for the test. Without that the test passed while the real app asked.
private final class TestKeychain {
    private let home = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("condu-home-\(UUID().uuidString.prefix(8))")
    private let realHome = ProcessInfo.processInfo.environment["HOME"]
    let url: URL
    let ref: SecKeychain

    init() throws {
        let folder = home.appendingPathComponent("Library/Keychains")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("test.keychain-db")
        setenv("HOME", home.path, 1)
        var made: SecKeychain?
        let status = SecKeychainCreate(url.path, 4, "test", false, nil, &made)
        ref = try #require(made, "no keychain: \(status)")
    }

    deinit {
        SecKeychainDelete(ref)
        if let h = realHome { setenv("HOME", h, 1) } else { unsetenv("HOME") }
        try? FileManager.default.removeItem(at: home)
    }

    /// Another program puts the key there and lets no one read it: what a newly built Condu finds.
    func foreignKey(label: String) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        p.arguments = ["add-generic-password", "-s", KeychainSeal.service, "-a", KeychainSeal.account, "-l", label,
                       "-X", String(repeating: "07", count: 32), "-T", "", url.path]
        try p.run()
        p.waitUntilExit()
        #expect(p.terminationStatus == 0)
    }

    /// What the items are called (their names may be read by anyone).
    var labels: [String] {
        var out: CFTypeRef?
        SecItemCopyMatching([kSecClass as String: kSecClassGenericPassword, kSecMatchSearchList as String: [ref],
                             kSecMatchLimit as String: kSecMatchLimitAll, kSecReturnAttributes as String: true] as CFDictionary, &out)
        return ((out as? [[String: Any]]) ?? []).compactMap { $0[kSecAttrLabel as String] as? String }
    }
}

@Suite struct TheKey {
    @Test func isMadeOnceAndReadAgainWithoutAQuestion() throws {
        let host = FakeHost(), chain = try TestKeychain()
        let first = KeychainSeal(gate: host.gate, keychain: chain.ref)
        #expect(!first.asks)
        #expect(chain.labels.isEmpty, "looking makes no key")
        #expect(first.open("bm90IHNlYWxlZCBoZXJl") == nil)
        #expect(chain.labels.isEmpty, "nor does opening")
        let sealed = try #require(first.seal("a link"))
        #expect(chain.labels == [KeychainSeal.label])
        let again = KeychainSeal(gate: host.gate, keychain: chain.ref)
        #expect(!again.asks)
        #expect(again.open(sealed) == "a link")
        #expect(again.unlock())
        #expect(chain.labels.count == 1)
        #expect(!FileManager.default.fileExists(atPath: host.gate.dataDir.appendingPathComponent("seal.key").path))
    }

    /// (If this ever brought up macOS' window, the test would wait here until
    /// someone answered; the time it takes tells. It did once: Condu gave the
    /// key a better name, and that alone made macOS ask at every start.)
    @Test func thatAnotherBuildMadeIsNotReadAndNothingIsAsked() throws {
        let host = FakeHost(), chain = try TestKeychain()
        try chain.foreignKey(label: "Condu clipboard key")
        let seal = KeychainSeal(gate: host.gate, keychain: chain.ref)
        let began = Date()
        #expect(seal.asks)
        #expect(seal.open("bm90IHNlYWxlZCBoZXJl") == nil)
        #expect(seal.seal("a link") == nil, "and no second key is made beside it")
        #expect(Date().timeIntervalSince(began) < 0.5, "nobody can have been asked in that time")
        #expect(chain.labels == ["Condu clipboard key"], "and it is left as it was")
        var may: DarwinBoolean = false
        SecKeychainGetUserInteractionAllowed(&may)
        #expect(may.boolValue, "macOS may ask again for everything else")
    }
}

/// The key as a file, as with any data folder but the user's own.
@Suite struct TheKeyFile {
    @Test func whatIsDamagedOrSealedByAnotherOpensToNothing() throws {
        let host = FakeHost(), other = FakeHost()
        let seal = KeychainSeal(gate: host.gate)
        let sealed = try #require(seal.seal("secret"))
        var bytes = try #require(Data(base64Encoded: sealed))
        bytes[bytes.count / 2] ^= 1
        let foreign = try #require(KeychainSeal(gate: other.gate).seal("secret"))
        for bad in [bytes.base64EncodedString(), String(sealed.prefix(10)), "", "not base64!", foreign] {
            #expect(seal.open(bad) == nil, "\(bad)")
        }
        #expect(seal.open(sealed) == "secret")
    }

    @Test func thatCannotBeReadIsNotReplaced() throws {
        let host = FakeHost(), files = FileManager.default
        let file = host.gate.dataDir.appendingPathComponent("seal.key")
        let sealed = try #require(KeychainSeal(gate: host.gate).seal("secret"))
        let key = try Data(contentsOf: file)
        defer { try? files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path) }
        try files.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
        let again = KeychainSeal(gate: host.gate)
        #expect(again.asks && again.seal("x") == nil && again.open(sealed) == nil)
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        #expect(try Data(contentsOf: file) == key)
        #expect(again.open(sealed) == "secret")
    }
}

@Suite struct LockedCalendars {
    static let secret = CalendarFeedsTab.secret
    private let light = Theme.builtins().first { $0.name == "light" }!.theme

    private func calendar(_ name: String) -> Data {
        let d = TestClock.monday
        let day = String(format: "%04d%02d%02d", d.year, d.month, d.day)
        return Data("BEGIN:VCALENDAR\r\nX-WR-CALNAME:\(name)\r\nBEGIN:VEVENT\r\nUID:1\r\nSUMMARY:Stand-up\r\nDTSTART:\(day)T150000\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n".utf8)
    }

    /// Two calendars in the data folder, as an earlier Condu left them.
    private func kept(_ host: FakeHost) throws {
        let seal = ScriptedSeal(gate: host.gate)
        host.keep("calendars.json", [KeptFeed(name: "Team", link: try #require(seal.seal(LockedCalendars.secret)), colour: 0),
                                     KeptFeed(name: "Family and friends with quite a long name", link: try #require(seal.seal("https://calendar.example.com/two.ics")), colour: 1)])
    }

    @Test func nothingIsAskedUntilTheButtonIsPressed() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        try kept(host)
        let net = host.fakeNet { _ in self.calendar("Team") }
        let seal = host.fakeSeal(locked: true)
        let panel = CalendarPanel(host: host)
        panel.start()
        panel.opened()
        #expect(seal.asked == 0 && net.asked.isEmpty)
        #expect(panel.badge == 1, "the tab shows there is something to look at")
        #expect(panel.debugState()["calendars"] as? Int == 0 && panel.debugState()["waiting"] as? Int == 2)
        var p = Draw.panel(panel, "calendar/locked")
        Draw.panel(panel, "calendar/locked-narrow", w: Draw.narrow.w)
        Draw.panel(panel, "calendar/locked-light", theme: light)
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        Draw.panel(panel, "tr/calendar-locked")
        Draw.panel(panel, "tr/calendar-locked-narrow", w: Draw.narrow.w)
        panel.act(Action("cal.manage"))
        Draw.panel(panel, "tr/calendars-locked")
        Draw.panel(panel, "tr/calendars-locked-narrow", w: Draw.narrow.w)
        I18n.shared.use(.en, folder: AppResources.url("lang"))
        Draw.panel(panel, "calendars/locked")
        Draw.panel(panel, "calendars/locked-narrow", w: Draw.narrow.w)
        panel.act(Action("cal.manage"))

        // The user says no: nothing is lost, and the button is still there.
        seal.answer = false
        #expect(Draw.click(panel, p, "cal.unlock"))
        #expect(seal.asked == 1 && net.asked.isEmpty)
        #expect(panel.feeds.lock == .refused)
        p = Draw.panel(panel, "calendar/refused")
        Draw.panel(panel, "calendar/refused-narrow", w: Draw.narrow.w)
        panel.opened()
        #expect(seal.asked == 1, "opening the tab again doesn't ask again")
        #expect(host.kept("calendars.json", [KeptFeed]()).count == 2)

        // And then yes.
        seal.answer = true
        #expect(Draw.click(panel, p, "cal.unlock"))
        #expect(seal.asked == 2)
        #expect(Set(net.asked) == [LockedCalendars.secret, "https://calendar.example.com/two.ics"])
        #expect(panel.feeds.state.feeds.map(\.colourIndex) == [0, 1])
        #expect(panel.feeds.lock == .open && panel.badge == 0)
        #expect(panel.debugState()["eventsOnPicked"] as? Int == 2)
        Draw.panel(panel, "calendar/unlocked")
        panel.stop()
    }

    @Test func pastingALinkAsksAndFollowsTheWaitingOnesToo() throws {
        TestClock.set()
        defer { TestClock.reset() }
        let host = FakeHost()
        try kept(host)
        host.fakeNet { _ in self.calendar("Third") }
        let seal = host.fakeSeal(locked: true)
        let board = host.fakeBoard()
        board.copy(PasteboardContent(text: "https://calendar.example.com/three.ics"))
        let panel = CalendarPanel(host: host)
        panel.start()
        panel.opened()
        panel.act(Action("cal.manage"))
        seal.answer = false
        panel.act(Action("cal.paste"))
        #expect(seal.asked == 1)
        #expect(panel.feeds.state.check == .noKey, "it says so, rather than losing the calendar at the next start")
        #expect(panel.feeds.state.feeds.isEmpty)
        Draw.panel(panel, "calendars/no-key")
        Draw.panel(panel, "calendars/no-key-narrow", w: Draw.narrow.w)
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        Draw.panel(panel, "tr/calendars-no-key-narrow", w: Draw.narrow.w)
        I18n.shared.use(.en, folder: AppResources.url("lang"))
        seal.answer = true
        panel.act(Action("cal.paste"))
        #expect(panel.feeds.state.feeds.count == 3 && panel.feeds.unopened.isEmpty && panel.feeds.lock == .open)
        #expect(host.kept("calendars.json", [KeptFeed]()).count == 3)
        panel.stop()
    }

    @Test func oneCanBeForgottenWithoutTheKeyAndTheOtherStays() throws {
        let host = FakeHost()
        try kept(host)
        let seal = host.fakeSeal(locked: true)
        let panel = CalendarPanel(host: host)
        panel.start()
        panel.opened()
        panel.act(Action("cal.manage"))
        let p = Draw.panel(panel, "calendars/locked-two")
        #expect(Draw.click(panel, p, "cal.forget:1"))
        #expect(host.kept("calendars.json", [KeptFeed]()).map(\.name) == ["Team"])
        panel.act(Action("cal.forget", "0"))
        #expect(host.kept("calendars.json", [KeptFeed(name: "x", link: "x", colour: 0)]).isEmpty)
        #expect(panel.feeds.lock == .open && panel.badge == 0 && seal.asked == 0)
        panel.stop()
    }

    @Test func theKeyUnlockedElsewhereIsFoundWhenTheTabOpens() throws {
        let host = FakeHost()
        try kept(host)
        host.fakeNet { _ in self.calendar("Team") }
        let seal = host.fakeSeal(locked: true)
        let panel = CalendarPanel(host: host)
        panel.start()
        seal.locked = false
        panel.opened()
        #expect(panel.feeds.state.feeds.count == 2 && panel.feeds.lock == .open && seal.asked == 0)
        panel.stop()
    }
}

@Suite struct LockedPrivateCopies {
    @Test func theClipboardTabSaysSoAndAPrivateCopyAsksWhenItIsPressed() throws {
        let host = FakeHost(config: "[clipboard]\nkeep_private = true\n")
        let seal = host.fakeSeal()
        let board = host.fakeBoard()
        let panel = ClipboardPanel(host: host)
        panel.start()
        board.copy(PasteboardContent(text: "made-up-secret", concealed: true))
        panel.look()
        seal.locked = true
        // One copied while the key is away is not kept, and macOS does not ask in the middle of the user's work.
        board.copy(PasteboardContent(text: "another", concealed: true))
        panel.look()
        panel.opened()
        #expect(seal.asked == 0)
        #expect(panel.debugState()["secret"] as? Int == 1 && panel.debugState()["locked"] as? Bool == true)
        let p = Draw.panel(panel, "clipboard/locked")
        Draw.panel(panel, "clipboard/locked-narrow", w: Draw.narrow.w)
        I18n.shared.use(.tr, folder: AppResources.url("lang"))
        Draw.panel(panel, "tr/clipboard-locked-narrow", w: Draw.narrow.w)
        I18n.shared.use(.en, folder: AppResources.url("lang"))
        let id = p?.hits.regions.first { $0.action.id == "clip.copy" }?.action.arg ?? ""
        seal.answer = false
        panel.act(Action("clip.copy", id))
        #expect(seal.asked == 1 && board.content?.text == "another")
        #expect(host.popups.last?.title == "The private copy stays sealed")
        seal.answer = true
        panel.act(Action("clip.copy", id))
        #expect(seal.asked == 2 && board.content?.text == "made-up-secret")
        #expect(panel.debugState()["locked"] as? Bool == false)
        seal.locked = true
        panel.opened()
        #expect(Draw.click(panel, p, "clip.unlock"))
        #expect(seal.asked == 3 && !seal.locked)
        panel.stop()
    }

    @Test func withoutPrivateCopiesTheKeyIsNotEvenLookedFor() {
        let host = FakeHost()
        host.fakeSeal(locked: true)
        let panel = ClipboardPanel(host: host)
        panel.start()
        panel.opened()
        #expect(panel.debugState()["locked"] as? Bool == false)
        panel.stop()
    }
}
