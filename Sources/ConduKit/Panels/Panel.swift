// Panels shown in the open island. Each tab is a `Panel`: it draws itself,
// says what can be clicked, and is told what happened. A tab costs nothing
// while closed: what it needs starts in `opened` and stops in `closed`.

import AppKit
import ConduCore

public enum Key: Equatable {
    case up, down, left, right, tab, escape
    /// Enter; `command` is whether ⌘ was held.
    case enter(command: Bool)
}

/// What a tab may ask of the island.
public protocol PanelHost: AnyObject {
    var config: Config { get }
    var gate: FileGate { get }
    var theme: Theme { get }
    var services: Services { get }
    var isOpen: Bool { get }
    /// Nobody can see the screen: its displays sleep, or another user's session is in front.
    var away: Bool { get }
    /// The island can be seen: not while nobody is there, nor while it is hidden or paused.
    var onView: Bool { get }
    /// The island is still on its way to its size.
    var moving: Bool { get }
    /// Which display the island is on, counted as macOS' screenshot tool counts them: 1 is the main one.
    var display: Int { get }
    /// Draw again soon: something the tab shows has changed.
    func redraw()
    func collapse()
    /// Takes the whole island off the screen, closed island and all, and brings it back: for a picture of the screen.
    func hide(_ on: Bool)
    func show(_ popup: Popup)
    func open(_ url: URL)
    /// Shows a file in the Finder.
    func reveal(_ url: URL)
    /// Sets one key in config.toml, as Settings does.
    func setConfig(table: String, key: String, value: String)
    func switchTo(_ panel: PanelID)
    /// Gives the keyboard to the field with this id at the next draw.
    func focus(_ field: String)
    /// Something that shows on the closed island started or stopped (music).
    func liveChanged()
}

open class Panel {
    public let id: PanelID
    public unowned let host: PanelHost
    /// For tabs with one list that scrolls.
    public var scroll = Scroll()

    /// Milliseconds that only count up, for what shows for a while.
    final var nowMs: Int { Int(Now.uptimeMs) }

    public init(id: PanelID, host: PanelHost) {
        self.id = id
        self.host = host
    }

    /// Once, when the app starts and the tab is switched on. For work that
    /// goes on while the island is closed (reminders, screen time).
    open func start() {}
    /// The tab is switched off or the app quits.
    open func stop() {}
    /// `host.away` or `host.onView` changed: what only shows may rest, or go on. Also after the Mac slept or its
    /// clock was set: a timer that waits for a moment waits anew.
    open func viewChanged() {}
    open func opened() {}
    open func closed() {}
    open func draw(_ p: Painter, _ r: Rect) {}
    /// Behind what `draw` draws, over all of the island below its tabs (`ground`); `body` is what `draw` will be given.
    open func ground(_ p: Painter, _ ground: Rect, body: Rect) {}

    /// A press on something this tab drew. By default a click (down and up on
    /// the same thing) is passed to `act`.
    open func press(_ press: Press) {
        if press.phase == .up { act(press.action) }
    }

    open func act(_ action: Action) {}
    open func fieldChanged(_ id: String, _ text: String) {}
    open func fieldCommitted(_ id: String, _ text: String) {}
    /// A key while the tab is open; true when it was used.
    open func key(_ key: Key) -> Bool { false }

    open func scrolled(dy: Double, x: Double, y: Double) {
        let before = scroll
        scroll.wheel(-dy)
        // (At the end of a list, or with nothing to scroll, the fingers' swing would draw the same tab over and over.)
        if scroll != before { host.redraw() }
    }

    /// Draws once more when `ms` are over: for a note or a question that goes away by itself. (Asking for
    /// frames until then would draw the whole tab 60 times a second.)
    final func redraw(after ms: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(ms + 20)) { [weak self] in
            guard let self = self, self.host.isOpen else { return }
            self.host.redraw()
        }
    }

    private var question: (about: Action, at: Int)?
    /// How long a question waits for its answer (ms).
    static let askMs = 3000

    /// Whether `about` was pressed a moment ago, and the press that means it is waited for.
    final func asked(_ about: Action) -> Bool {
        question.map { $0.about == about && nowMs - $0.at < Panel.askMs } ?? false
    }

    /// What can't be taken back needs two presses: false for the first, which only asks.
    final func meant(_ about: Action) -> Bool {
        if asked(about) {
            question = nil
            return true
        }
        question = (about, nowMs)
        redraw(after: Panel.askMs)
        return false
    }

    final func unask() { question = nil }

    /// Something was copied from the island: it closes, and says so.
    final func closeCopied() {
        host.collapse()
        host.show(Popup(kind: .word, symbols: ["checkmark.circle.fill", "checkmark"], title: tr("Copied"), key: "copied"))
    }

    private var unkept: (() -> Bool)?

    /// Writes what the user wrote. When that fails (a full disk) it is said, once, and `write` waits for `keepAgain`.
    final func keep(_ write: @escaping () -> Bool) {
        let failed = !write()
        if failed, unkept == nil {
            host.show(Popup(kind: .message, symbols: ["exclamationmark.triangle"], title: tr("That couldn't be saved"),
                            body: tr("Is the disk full? Condu tries again."), canWait: true, key: "unkept"))
        }
        unkept = failed ? write : nil
    }

    /// Tries again what couldn't be written: when the tab closes and when Condu quits.
    final func keepAgain() {
        if let write = unkept { keep(write) }
    }

    /// Files dragged over the island: whether this tab takes them.
    open func accepts(_ urls: [URL]) -> Bool { false }
    open func dropped(_ urls: [URL]) {}
    /// Files are held over the island, which this tab would take.
    public final var filesHeld = false
    /// What is dragged out of the island when `action`'s region is dragged.
    open func dragItems(_ action: Action) -> [NSPasteboardWriting] { [] }
    open func dragEnded(_ action: Action, operation: NSDragOperation) {}
    open func dragOperations(_ action: Action) -> NSDragOperation { .copy }

    /// The field that takes the keyboard when the tab is opened by its key or its tab is clicked.
    open var keyboardField: String? { nil }
    /// While true the island stays open though the pointer has left (a field has the keyboard).
    open var holdsOpen: Bool { false }
    /// Whether something of this tab is going on that the closed island shows.
    open var isLive: Bool { false }
    /// Draws that on the closed island; false to leave it to the clock.
    open func drawClosed(_ p: Painter, _ layout: IslandLayout) -> Bool { false }
    /// How many new things the closed island should count (notifications).
    open var badge: Int { 0 }
    open func configChanged() {}
    /// What the tab holds, for the end-to-end tests to look at. Counts and names of things, never their content.
    open func debugState() -> [String: Any] { [:] }
}

/// The adapters to macOS a tab may use. Tests put their own in.
public final class Services {
    public var slots: [String: Any] = [:]
    public init() {}

    /// The adapter kept under `key`, made by `make` the first time it is asked for.
    public func get<T>(_ key: String, _ make: () -> T) -> T {
        if let have = slots[key] as? T { return have }
        let made = make()
        slots[key] = made
        return made
    }
}

/// A tab that is not built yet.
final class ComingPanel: Panel {
    override func draw(_ p: Painter, _ r: Rect) {
        p.empty(id.symbols[0], tr(id.title), tr("Coming in a later version"), in: r)
    }
}

public enum PanelFactory {
    /// Makers for the tabs, by id (see `PanelRegistry`).
    public static var makers: [PanelID: (PanelHost) -> Panel] = [:]

    public static func make(_ id: PanelID, _ host: PanelHost) -> Panel {
        makers[id]?(host) ?? ComingPanel(id: id, host: host)
    }
}
