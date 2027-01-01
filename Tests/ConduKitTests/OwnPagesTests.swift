// What Condu itself has to say: the page of the first start and the one about a newer Condu. How they are drawn, in every
// language, and when the island brings them.

import AppKit
import CryptoKit
import Testing
@testable import ConduCore
@testable import ConduKit

@MainActor @Suite struct OwnPagesTests {
    let host = FakeHost()

    // MARK: The first start

    @Test func theFirstPageShowsEveryTabAndAClickSwitchesOneOff() {
        var done = 0
        let page = FirstPage(host: host) { done += 1 }
        host.show(FirstPage.popup)
        var painter = Draw.panel(page, "first/all", own: true)
        #expect(PanelID.standard.allSatisfy { painter?.hits.region(for: Action("first.tab", $0.rawValue)) != nil })
        for off in ["ai", "wallpapers", "taskmgr", "screentime"] { #expect(Draw.click(page, painter, "first.tab:\(off)")) }
        #expect(host.config.panelOrder == [.music, .search, .calendar, .todo, .notes, .widgets, .tools, .shelf, .clipboard, .notifications, .controls])
        painter = Draw.panel(page, "first/some", order: host.config.panelOrder, own: true)
        // On again, it has its old place.
        #expect(Draw.click(page, painter, "first.tab:ai"))
        #expect(host.config.panelOrder.prefix(3) == [.music, .search, .ai])
        #expect(done == 0 && Draw.click(page, painter, "first.done") && done == 1)
        host.theme = Theme.builtins().first { $0.name == "light" }?.theme ?? host.theme
        Draw.panel(page, "first/light", theme: host.theme, own: true)
    }

    @Test func oneTabHasToStay() {
        let host = FakeHost(config: "panels = [\"notes\"]")
        let page = FirstPage(host: host) {}
        #expect(Draw.click(page, Draw.panel(page, "first/one", order: [.notes], own: true), "first.tab:notes"))
        #expect(host.config.panelOrder == [.notes] && host.sets.isEmpty)
    }

    /// The island as the app starts it, on data nobody has used.
    private func island() -> IslandController {
        _ = NSApplication.shared
        PanelRegistry.registerAll()
        let island = IslandController(store: ConfigStore(gate: host.gate), services: host.services)
        island.store.onChange = { [weak island] in island?.configChanged() }
        island.store.set(table: "general", key: "language", value: "\"en\"")
        island.store.set(table: "island", key: "hover_delay_ms", value: "0")
        island.heedOnlyTests()
        island.start()
        return island
    }

    private func press(_ island: IslandController, _ action: String) {
        island.pressed(Press(action: Action(parsing: action), phase: .up, x: 0, y: 0, rect: .zero))
    }

    private func kept() -> IslandState { host.kept("state.json", IslandState()) }

    @Test func thePointerOnTheGreetingOpensThePageAndComingBackItGoesOnThere() {
        let island = island()
        defer { island.shutdown() }
        island.greet()
        #expect(island.popup?.key == "first" && kept().choosing == true)
        island.pointer(inside: true)
        #expect(island.isOpen && island.page is FirstPage && island.popup == nil)
        press(island, "first.tab:ai")
        #expect(!island.config.panelOrder.contains(.ai) && island.page is FirstPage)
        // The tab behind it goes too: nobody sees that, and the page stays.
        press(island, "first.tab:music")
        #expect(island.page is FirstPage && island.active == .search)
        // Left without an answer.
        island.pointer(inside: false)
        island.collapse()
        #expect(island.page == nil && island.popup == nil, "the greeting has done its work")
        island.pointer(inside: true)
        #expect(island.page is FirstPage && !island.config.panelOrder.contains(.ai))
        press(island, "first.done")
        #expect(island.isOpen && island.page == nil && island.first == nil && kept().choosing == nil)
        island.collapse()
        island.expand()
        #expect(island.page == nil && island.active == .search)
    }

    @Test func aGreetingNobodySawLosesNothing() {
        let was = Now.offset
        defer { Now.offset = was }
        let island = island()
        defer { island.shutdown() }
        island.greet()
        Now.offset += 50
        island.timeJumped()
        #expect(island.popup?.key == "first", "it stays longer than any other")
        Now.offset += 11
        island.timeJumped()
        #expect(island.popup == nil)
        island.expand()
        #expect(island.page is FirstPage)
    }

    @Test func searchInBetweenLeavesThePageWaitingAndATabEndsIt() {
        let island = island()
        defer { island.shutdown() }
        island.greet()
        island.expand()
        island.toggle(.search)
        #expect(island.isOpen && island.page == nil && island.active == .search && island.first != nil)
        island.toggle(.search)
        #expect(!island.isOpen)
        island.expand()
        #expect(island.page is FirstPage)
        // The tab that was in front anyway: a click on its sign shows it.
        press(island, "tab:search")
        #expect(island.page == nil && island.active == .search && island.first == nil && kept().choosing == nil)
    }

    @Test func whatIsKeptSurvivesAnotherTabAndAnotherStart() {
        let first = island()
        first.greet()
        first.tell(of: "9.0.0")
        first.expand(.notes)
        first.shutdown()
        #expect(kept().tab == "notes" && kept().choosing == true && kept().told == "9.0.0")
        let second = island()
        defer { second.shutdown() }
        #expect(second.noteVersion().choosing == true && second.told == "9.0.0")
    }

    // MARK: A newer Condu

    private static let news = Lang.allCases.flatMap { l in
        (1...3).map { "\(l.rawValue)\tThe number \($0) of what it brings\tAnd a little more about it, which takes a second line where the card is narrow." }
    }.joined(separator: "\n")

    private func updater(_ news: String) throws -> Updater {
        let makers = P256.Signing.PrivateKey(), address = "https://updates.example.com/update.json", hash = String(repeating: "0a", count: 32)
        let json = try JSONSerialization.data(withJSONObject: [
            "version": "9.0.0", "url": "https://updates.example.com/Condu.zip", "size": 10, "sha256": hash,
            "signature": makers.signature(for: UpdateFeed.signed(version: "9.0.0", size: 10, sha256: hash)).derRepresentation.base64EncodedString(),
            "news": news, "newsSignature": makers.signature(for: UpdateFeed.signedNews(version: "9.0.0", news: news)).derRepresentation.base64EncodedString(),
        ])
        host.fakeNet { $0 == address ? json : nil }
        let folder = host.root.appendingPathComponent("Applications/Condu.app")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let u = Updater(services: host.services, gate: host.gate, key: makers.publicKey.derRepresentation.base64EncodedString(), running: "1.0.0", bundle: folder)
        u.look(at: address)
        return u
    }

    @Test func thePageSaysWhatTheUpdateBringsAndHowItGoes() throws {
        let u = try updater(Self.news), feed = try #require(u.found)
        var pressed = 0
        let page = UpdatePage(host: host, updater: u, feed: feed) { pressed += 1 }
        let painter = Draw.panel(page, "update/out", own: true)
        #expect(Draw.click(page, painter, "update.install") && pressed == 1)
        #expect(Draw.click(page, painter, "update.changes") && host.opened == [AppServices.changes])
        // No package comes: it says so, and the button tries the same one again.
        u.install {}
        #expect(u.state == .failed(.noAnswer))
        #expect(Draw.click(page, Draw.panel(page, "update/failed", own: true), "update.install") && pressed == 2)
        // On its way: nothing to press but the list of changes.
        host.services.work.inTurn = { _ in }
        u.install {}
        #expect(u.state == .installing(feed))
        #expect(!Draw.click(page, Draw.panel(page, "update/installing", own: true), "update.install"))
    }

    @Test func withoutLinesItLeadsToTheListOfChanges() throws {
        let u = try updater("")
        let page = UpdatePage(host: host, updater: u, feed: try #require(u.found)) {}
        #expect(Draw.panel(page, "update/no-lines", own: true)?.hits.region(for: Action("update.changes")) != nil)
    }

    @Test func thePopupAboutItLeadsToItsPageAndIsNoNewsOfTheDay() throws {
        let u = try updater(Self.news), feed = try #require(u.found), island = island()
        defer { island.shutdown() }
        island.updatePage = { [unowned island] in UpdatePage(host: island, updater: u, feed: feed) {} }
        var said = 0
        let watch = NotificationCenter.default.addObserver(forName: IslandController.said, object: nil, queue: nil) { _ in said += 1 }
        defer { NotificationCenter.default.removeObserver(watch) }
        island.show(Popup(kind: .message, symbols: ["bell"], title: "Condu 9.0.0 is out", body: "", action: Action("update"), canWait: true, key: "update"))
        #expect(said == 0)
        press(island, "popup")
        #expect(island.isOpen && island.page is UpdatePage)
        island.collapse()
        #expect(island.popup == nil)
        island.expand()
        #expect(island.page == nil, "it comes only from its popup")
    }
}
