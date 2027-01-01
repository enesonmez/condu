// The Settings window: the pages at the left and boxes with switches, choices
// and sliders at the right, in the Mac's light or dark. Every change is written
// straight into config.toml, which the island already watches, so there is no
// "Apply" and nothing to forget. What it is made of is in SettingsParts.swift.
//
// Each tab has its settings on a page of its own, found through the island's
// row of signs. The page of the island shows the island itself, which follows a
// slider while it is dragged; what is written is only where it is let go.
//
// Below a setting that needs a permission of macOS stands whether it is there,
// with a button while it isn't; the Permissions page lists them all. While the
// window is open they are looked up again every two seconds, so what the user
// changes in System Settings beside it shows here by itself.

import AppKit
import ConduCore

public final class SettingsController: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSTextFieldDelegate {
    public let store: ConfigStore
    /// Rows that are something to do ("Show in Finder"): the app carries them out.
    public var onAction: ((String) -> Void)?
    /// What a row that does something says just now in place of its usual words, already in the user's language.
    public var says: (String) -> (detail: String, button: String)? = { _ in nil }
    /// Shows macOS' window for picking a folder, and hands over the one that was picked.
    public var pickFolder: ((@escaping (URL) -> Void) -> Void)?
    /// Where a permission stands; looking must not bring up a question.
    public var permission: (Need) -> Permission = { _ in .unknown }
    /// The button beside a permission was pressed.
    public var onPermission: ((Need) -> Void)?
    /// One of those on view was given or taken back.
    public var onPermissionsChanged: (() -> Void)?
    public private(set) var window: NSWindow?

    /// The colours of the desktop's picture, when they are known.
    public var wallpaper: () -> Theme? = { nil }
    /// What a newer Condu that is out brings; empty while there is none.
    public var brings: () -> [(title: String, detail: String)] = { [] }
    /// What the island shows closed when nothing is going on: "auto" depends on what macOS lets Condu see.
    public var resting: (IslandConfig) -> Idle = { $0.idle.resolved(seesIcons: true) }
    /// What the Mac's screens are like, the main one first.
    public var screens: () -> [ScreenInfo] = { NSScreen.screens.map(Screens.info) }

    /// A new combination of keys is waited for (true), or no longer: Condu's own keys are let go meanwhile.
    public var onRecording: ((Bool) -> Void)?
    /// Whether macOS would give Condu this combination.
    public var freeKey: (String) -> Bool = { _ in true }

    /// The row a new combination is waited for, and what was wrong with the last one pressed.
    private(set) var recording: String? {
        didSet {
            keyHint = nil
            guard (recording == nil) != (oldValue == nil) else { return }
            keyWatch.map(NSEvent.removeMonitor)
            keyWatch = recording == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self = self, event.window === self.window else { return event }
                if !event.isARepeat { self.pressed(event.keyCode, event.modifierFlags) }
                return nil
            }
            onRecording?(recording != nil)
        }
    }
    private var keyHint: String?
    private var keyWatch: Any?
    /// The question before all settings go back, and after it the name of the file the old ones are in.
    private(set) var asking = false
    private var kept: String?

    private let pages = SettingsModel.pages()
    /// Those in the list at the left. The rest are the tabs' own.
    private lazy var listed = pages.filter { $0.tab == nil }
    /// Which page is on view.
    private(set) var page = "general" {
        // Something half written on the page that is left counts as finished. The next one is read from its top.
        willSet {
            guard newValue != page else { return }
            window?.endEditing(for: nil)
            scroll.documentView?.scroll(.zero)
            (recording, asking, kept) = (nil, false, nil)
        }
    }
    /// The tab whose settings were looked at last.
    private var tab = PanelID.music
    /// The box that folds is open. (Internal, for the tests.)
    var unfolded = false
    /// The preview shows the closed island.
    private(set) var previewsClosed = false
    private(set) weak var preview: IslandPreview?
    /// A slider is held. (macOS sends its action with the press, with each move and with the release.)
    var dragging: () -> Bool = { NSApp.currentEvent.map { $0.type == .leftMouseDown || $0.type == .leftMouseDragged } ?? false }
    /// The page on view, and its rows that do something just now.
    private var current: SettingsPage { SettingsModel.pages(store.config).first { $0.id == page } ?? pages[0] }
    private var idle: Set<String> { SettingsModel.idle(store.config, notched: screens().allSatisfy(\.hasNotch)) }
    private let list = NSTableView()
    /// All of the page: what stays at its top, and what scrolls below that.
    private let holder = NSView()
    private let pinned = NSStackView()
    private let content = NSStackView()
    private let scroll = NSScrollView()
    private static let width = 544.0
    /// Something was written in the field that has the keyboard, and not taken yet.
    private var writing = false
    /// What is said about permissions on the page on view, by row.
    public private(set) var needs: [String: NeedLine] = [:]
    private var looks: Timer?
    /// It was open and isn't any more: what changes meanwhile is shown when it is opened again.
    private var closed = false

    public init(store: ConfigStore) {
        self.store = store
    }

    public var isVisible: Bool { window?.isVisible ?? false }
    public func show(page: String? = nil) {
        prepare(page: page)
        lookNowAndThen()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// Makes the window ready without showing it. (Internal, for the tests.)
    func prepare(page: String? = nil) {
        if window == nil { build() } else { lookAtPermissions() }
        if closed {
            closed = false
            refresh()
        }
        if let page = page, pages.contains(where: { $0.id == page }) { select(page) }
    }

    public func close() {
        window?.close()
    }

    /// The settings changed (here or in the file): show what they are now.
    public func refresh() {
        guard let window = window, !closed else { return }
        // Not from under the pointer: once it is let go.
        guard !pointerBusy else { return soon { [weak self] in self?.refresh() } }
        // The language may be another one now. (Read again, the list has nothing selected.)
        window.title = tr("Condu Settings")
        list.reloadData()
        select(page)
    }

    /// A slider is being dragged or a menu is open.
    private var pointerBusy: Bool { RunLoop.main.currentMode == .eventTracking }

    /// In the next turn of the main thread in which the pointer is free.
    private func soon(_ job: @escaping () -> Void) {
        RunLoop.main.perform(inModes: [.default], block: job)
    }

    // MARK: Permissions

    private func lines() -> [String: NeedLine] {
        let values = SettingsModel.values(store.config)
        var out: [String: NeedLine] = [:]
        for row in current.rows { out[row.id] = SettingsModel.line(row, values[row.id], permission) }
        return out
    }

    /// Looks the permissions of the page on view up again; the page is laid out anew only when one changed.
    public func lookAtPermissions() {
        guard window != nil, !pointerBusy, !needs.isEmpty, lines() != needs else { return }
        fill()
        onPermissionsChanged?()
    }

    private func lookNowAndThen() {
        guard looks == nil else { return }
        looks = Timer.main(2, repeats: true, tolerance: 0.5) { [weak self] _ in
            // (Covered or in the Dock nobody reads them, and asking takes the main thread up to 35 ms.)
            if self?.window?.occlusionState.contains(.visible) == true { self?.lookAtPermissions() }
        }
    }

    @objc private func needPressed(_ sender: NSButton) {
        if let id = sender.identifier?.rawValue { pressNeed(id) }
    }

    /// The button below the row `id`. (Also the way the tests press it.)
    public func pressNeed(_ id: String) {
        guard needs[id]?.button != nil, let need = SettingsModel.row(id, store.config)?.needs else { return }
        onPermission?(need)
    }

    private func needButton(_ id: String, _ title: String) -> PillButton {
        let b = PillButton(title)
        b.press(self, #selector(needPressed(_:)))
        b.identifier = NSUserInterfaceItemIdentifier(id)
        return b
    }

    /// "✓ Accessibility is allowed", or what is missing and the button for it.
    private func needView(_ id: String, _ line: NeedLine) -> NSView {
        let names: [NeedLine.Mark: (String, NSColor)] = [.good: ("checkmark", SettingsLook.on), .missing: ("exclamationmark.triangle.fill", SettingsLook.warn),
                                                         .plain: ("info.circle", SettingsLook.quiet)]
        let (symbol, colour) = names[line.mark] ?? ("info.circle", SettingsLook.quiet)
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        icon.contentTintColor = colour
        icon.setContentHuggingPriority(.required, for: .horizontal)
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        let text = SettingsLook.label(line.text, size: 11.5, weight: .regular, color: line.mark == .missing ? SettingsLook.warn : SettingsLook.quiet, wraps: true)
        var views: [NSView] = [icon, text]
        if let title = line.button {
            let b = needButton(id, title)
            views.append(b)
        }
        let stack = NSStackView(views: views)
        stack.spacing = 5
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    // MARK: Building

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 640),
                         styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        // Its name is there for macOS' list of windows; in it each page has its own.
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.title = tr("Condu Settings")
        w.isReleasedWhenClosed = false
        w.delegate = self
        // The controls are made anew with every change: Tab has to find the new ones.
        w.autorecalculatesKeyViewLoop = true
        w.center()

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("page"))
        column.width = 200
        list.addTableColumn(column)
        list.headerView = nil
        list.rowHeight = 38
        list.intercellSpacing = .zero
        list.dataSource = self
        list.delegate = self
        list.backgroundColor = .clear
        list.style = .plain
        let listScroll = NSScrollView()
        listScroll.translatesAutoresizingMaskIntoConstraints = false
        listScroll.documentView = list
        listScroll.drawsBackground = false
        listScroll.hasVerticalScroller = true
        listScroll.autohidesScrollers = true

        for (stack, spacing) in [(pinned, 14.0), (content, 16.0)] {
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = spacing
            stack.translatesAutoresizingMaskIntoConstraints = false
        }
        let clip = FlippedView()
        clip.translatesAutoresizingMaskIntoConstraints = false
        clip.addSubview(content)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = clip
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false

        let root = GroundView(SettingsLook.ground), side = GroundView(SettingsLook.side)
        root.translatesAutoresizingMaskIntoConstraints = true
        holder.translatesAutoresizingMaskIntoConstraints = false
        side.addSubview(listScroll)
        holder.addSubview(pinned)
        holder.addSubview(scroll)
        root.addSubview(side)
        root.addSubview(holder)
        // (A scroll bar that takes a strip of its own finds it in the margin at the right.)
        NSLayoutConstraint.activate([
            side.leadingAnchor.constraint(equalTo: root.leadingAnchor), side.topAnchor.constraint(equalTo: root.topAnchor),
            side.bottomAnchor.constraint(equalTo: root.bottomAnchor), side.widthAnchor.constraint(equalToConstant: 200),
            listScroll.leadingAnchor.constraint(equalTo: side.leadingAnchor), listScroll.trailingAnchor.constraint(equalTo: side.trailingAnchor),
            listScroll.topAnchor.constraint(equalTo: side.topAnchor, constant: 52), listScroll.bottomAnchor.constraint(equalTo: side.bottomAnchor),
            holder.leadingAnchor.constraint(equalTo: side.trailingAnchor), holder.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            holder.topAnchor.constraint(equalTo: root.topAnchor), holder.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            pinned.leadingAnchor.constraint(equalTo: holder.leadingAnchor, constant: 28), pinned.widthAnchor.constraint(equalToConstant: SettingsController.width),
            pinned.topAnchor.constraint(equalTo: holder.topAnchor, constant: 24),
            scroll.topAnchor.constraint(equalTo: pinned.bottomAnchor, constant: 14), scroll.bottomAnchor.constraint(equalTo: holder.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: holder.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: holder.trailingAnchor),
            clip.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            content.topAnchor.constraint(equalTo: clip.topAnchor), content.leadingAnchor.constraint(equalTo: clip.leadingAnchor, constant: 28),
            content.widthAnchor.constraint(equalToConstant: SettingsController.width), content.bottomAnchor.constraint(equalTo: clip.bottomAnchor, constant: -24),
        ])
        root.frame = NSRect(x: 0, y: 0, width: 800, height: 640)
        w.contentView = root
        window = w
        list.reloadData()
        select(page)
    }

    /// Where the page `id` stands in the list: a tab's own under "Tabs".
    private func place(_ id: String) -> Int {
        listed.firstIndex { $0.id == id } ?? listed.firstIndex { $0.id == SettingsModel.tabsPage } ?? 0
    }

    private func select(_ id: String) {
        page = id == SettingsModel.tabsPage ? tab.rawValue : id
        if let t = PanelID(rawValue: page) { tab = t }
        list.selectRowIndexes(IndexSet(integer: place(page)), byExtendingSelection: false)
        fill()
    }

    public func numberOfRows(in tableView: NSTableView) -> Int { listed.count }

    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = PageCell(listed[row])
        cell.on = row == place(page)
        return cell
    }

    public func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? { PageRow() }

    public func tableViewSelectionDidChange(_ notification: Notification) {
        guard list.selectedRow >= 0, list.selectedRow != place(page) else { return }
        select(listed[list.selectedRow].id)
    }

    /// Lays out the open page with the values the config has now.
    private func fill() {
        let giveBack = takeKeyboard()
        defer { giveBack() }
        (pinned.arrangedSubviews + content.arrangedSubviews).forEach { $0.removeFromSuperview() }
        let page = current, values = SettingsModel.values(store.config), idle = self.idle
        needs = lines()

        if let tab = page.tab { pin(signs(tab)) }
        pin(heading(page, values))
        let problems = store.problems.prefix(6).map { "\n" + $0.description }.joined()
        if store.stuck {
            warn(tr("config.toml can't be read as it is. Your settings stay as they were, and none can be changed until it is mended.")
                + problems)
        } else if store.shut {
            warn(tr("config.toml can't be written to"))
        } else if !problems.isEmpty, page.id == "about" {
            warn(tr("config.toml has lines Condu doesn't understand:") + problems)
        }
        if page.id == "island" { pin(stage()) }
        if page.id == "permissions" {
            pin(SettingsLook.label(tr("Condu works without any of these; only what needs one is missing."), size: 12.5, weight: .regular, color: SettingsLook.quiet, wraps: true))
        }

        // What a newer Condu brings stands first, with the button that installs it.
        let brought = page.id == "general" ? brings() : []
        func newer(_ box: SettingsBox) -> Bool { !brought.isEmpty && box.rows.contains { $0.id == "action.update" } }
        for box in page.boxes.filter(newer) + page.boxes.filter({ !newer($0) }) {
            let rows = box.rows.filter { !idle.contains($0.id) }
            let news = rows.filter { $0.key.hasPrefix("news-") }
            var lines: [NSView]
            if box.folds, !unfolded { lines = [] } else if page.tab == .ai { lines = [assistants(rows, values)] } else if case .fixedKeys? = rows.first?.control {
                lines = [keyList(rows)]
            } else {
                lines = (news.isEmpty ? [] : [tidings(news.map { (tr($0.label), tr($0.detail)) })]) + rows.filter { !news.contains($0) }.map { rowView($0, values[$0.id]) }
                if newer(box) { lines.insert(tidings(brought), at: 1) }
            }
            if box.folds { lines.insert(fold(box, rows, values), at: 0) }
            add(boxView(!news.isEmpty ? trf("New in Condu {}", News.version) : box.folds || box.title.isEmpty ? "" : tr(box.title), lines), to: content)
            if box.folds, unfolded, rows.count < box.rows.count - 1 {
                let note = SettingsLook.label(tr("The closed island and the thin line have no sizes here: the notch of this Mac decides them."), size: 11.5, weight: .regular,
                                              color: SettingsLook.quiet, wraps: true)
                content.setCustomSpacing(8, after: content.arrangedSubviews.last!)
                add(note, to: content)
            }
        }
    }

    private func add(_ view: NSView, to stack: NSStackView) {
        stack.addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }

    private func pin(_ view: NSView) { add(view, to: pinned) }

    /// The page's name; on a tab's page also whether the island shows it.
    private func heading(_ page: SettingsPage, _ values: [String: SettingValue]) -> NSView {
        let title = SettingsLook.label(page.id == "about" ? "Condu" : tr(page.title), size: 28)
        title.font = Painter.font(28, .heavy, round: true)
        if page.id == "about" { return badge(title) }
        guard let row = page.shown, let control = makeControl(row, values[row.id]) else { return title }
        let words = SettingsLook.label(tr("Show in the island"), size: 12.5, color: SettingsLook.quiet)
        control.identifier = NSUserInterfaceItemIdentifier(row.id)
        control.setAccessibilityLabel(words.stringValue)
        let line = NSStackView(views: [title, NSView(), words, control])
        line.spacing = 10
        words.setContentCompressionResistancePriority(.required, for: .horizontal)
        return line
    }

    /// Condu's icon, its name and its version.
    private func badge(_ title: NSTextField) -> NSView {
        let icon = NSImageView()
        icon.image = NSApp.applicationIconImage
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.setAccessibilityElement(false)
        NSLayoutConstraint.activate([icon.widthAnchor.constraint(equalToConstant: 68), icon.heightAnchor.constraint(equalToConstant: 68)])
        let words = NSStackView(views: [title, SettingsLook.label(trf("Version {}", conduVersion), color: SettingsLook.quiet),
                                        SettingsLook.label(tr("A Dynamic Island for the Mac. Free and open source."), size: 11.5, weight: .regular, color: SettingsLook.quiet)])
        words.orientation = .vertical
        words.alignment = .leading
        words.spacing = 1
        let line = NSStackView(views: [icon, words])
        line.spacing = 14
        return line
    }

    /// All tabs as the island has them, those it doesn't show too: the way to the settings of each.
    private func signs(_ open: PanelID) -> NSView {
        let shown = store.config.panelOrder, all = PanelID.allCases.reduce(shown.map(\.rawValue)) { $0.contains($1.rawValue) ? $0 : PanelID.with($0, adding: $1) }
        let row = NSStackView(views: PanelID.order(all).map { tab in
            let b = SignButton(tab, on: tab == open, shown: shown.contains(tab))
            b.identifier = NSUserInterfaceItemIdentifier("sign.\(tab.rawValue)")
            b.press(self, #selector(signPressed(_:)))
            return b
        })
        row.distribution = .equalSpacing
        row.spacing = 1
        row.edgeInsets = NSEdgeInsets(top: 0, left: 9, bottom: 0, right: 9)
        row.setAccessibilityLabel(tr("Tabs"))
        let ground = GroundView(SettingsLook.petrol.ns, radius: 22)
        fill(ground, with: row)
        ground.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return ground
    }

    /// The island as it is now, and the two buttons that open and close it there.
    private func stage() -> NSView {
        let view = IslandPreview(store.config, closed: previewsClosed, on: screens().first ?? ScreenInfo(id: "none", width: 1440, height: 900),
                                 resting: resting) { [weak self] in
            $0.resolvedTheme(wallpaper: self?.wallpaper(), systemAccent: RGBA(NSColor.controlAccentColor))
        }
        view.heightAnchor.constraint(equalToConstant: 186).isActive = true
        let buttons = NSStackView(views: [(tr("Opened"), "preview.open", !previewsClosed), (tr("Closed"), "preview.closed", previewsClosed)].map { words, id, on in
            let b = SegmentButton(words, on: on)
            b.identifier = NSUserInterfaceItemIdentifier(id)
            b.press(self, #selector(previewPressed(_:)))
            return b
        })
        buttons.spacing = 2
        buttons.edgeInsets = NSEdgeInsets(top: 2, left: 2, bottom: 2, right: 2)
        let ground = GroundView(RGBA(0x0A, 0x1C, 0x22, 0x99).ns, radius: 13)
        fill(ground, with: buttons)
        view.addSubview(ground)
        NSLayoutConstraint.activate([ground.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
                                     ground.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -9)])
        preview = view
        return view
    }

    private func fill(_ outer: NSView, with inner: NSView) {
        inner.translatesAutoresizingMaskIntoConstraints = false
        outer.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: outer.leadingAnchor), inner.trailingAnchor.constraint(equalTo: outer.trailingAnchor),
            inner.topAnchor.constraint(equalTo: outer.topAnchor), inner.bottomAnchor.constraint(equalTo: outer.bottomAnchor),
        ])
    }

    /// `lines` in a box, with a thin line between two of them.
    private func boxView(_ title: String, _ lines: [NSView]) -> NSView {
        let inner = NSStackView(), ground = GroundView(SettingsLook.box, radius: 16)
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 0
        for (i, line) in lines.enumerated() {
            if i > 0 {
                let rule = GroundView(SettingsLook.line)
                inner.addArrangedSubview(rule)
                NSLayoutConstraint.activate([rule.heightAnchor.constraint(equalToConstant: 1), rule.widthAnchor.constraint(equalTo: inner.widthAnchor, constant: -28),
                                             rule.centerXAnchor.constraint(equalTo: inner.centerXAnchor)])
            }
            add(line, to: inner)
        }
        fill(ground, with: inner)
        guard !title.isEmpty else { return ground }
        let words = SettingsLook.label(title, size: 12, weight: .bold, color: SettingsLook.quiet)
        let whole = NSStackView()
        whole.orientation = .vertical
        whole.alignment = .leading
        whole.spacing = 6
        whole.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 0)
        whole.addArrangedSubview(words)
        whole.addSubview(ground)
        whole.addArrangedSubview(ground)
        NSLayoutConstraint.activate([ground.leadingAnchor.constraint(equalTo: whole.leadingAnchor), ground.trailingAnchor.constraint(equalTo: whole.trailingAnchor)])
        return whole
    }

    /// The first line of a box that folds.
    private func fold(_ box: SettingsBox, _ rows: [SettingRow], _ values: [String: SettingValue]) -> NSView {
        let line = ClickableRow(), label = SettingsLook.label(tr(box.title)), button = FoldButton(open: unfolded)
        button.identifier = NSUserInterfaceItemIdentifier("fold")
        button.setAccessibilityLabel(label.stringValue)
        button.press(self, #selector(foldPressed(_:)))
        line.button = button
        line.translatesAutoresizingMaskIntoConstraints = false
        line.addSubview(label)
        line.addSubview(button)
        var last: NSView = button
        let usual = SettingsModel.values(Config())
        if unfolded, rows.contains(where: { values[$0.id] != usual[$0.id] }) {
            let back = PillButton(tr("Put these back"))
            back.identifier = NSUserInterfaceItemIdentifier("fold.back")
            back.press(self, #selector(backPressed(_:)))
            line.addSubview(back)
            NSLayoutConstraint.activate([back.trailingAnchor.constraint(equalTo: button.leadingAnchor, constant: -4), back.centerYAnchor.constraint(equalTo: line.centerYAnchor)])
            last = back
        }
        NSLayoutConstraint.activate([
            line.heightAnchor.constraint(equalToConstant: 44),
            label.leadingAnchor.constraint(equalTo: line.leadingAnchor, constant: 14), label.centerYAnchor.constraint(equalTo: line.centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: last.leadingAnchor, constant: -12),
            button.trailingAnchor.constraint(equalTo: line.trailingAnchor, constant: -8), button.centerYAnchor.constraint(equalTo: line.centerYAnchor),
        ])
        return line
    }

    private func warn(_ words: String) {
        let ground = GroundView(SettingsLook.warnGround, radius: 16), label = SettingsLook.label(words, size: 12, color: SettingsLook.warn, wraps: true)
        ground.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: ground.leadingAnchor, constant: 14), label.trailingAnchor.constraint(equalTo: ground.trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: ground.topAnchor, constant: 11), label.bottomAnchor.constraint(equalTo: ground.bottomAnchor, constant: -11),
        ])
        pin(ground)
    }

    /// Takes the keyboard from the control that has it, before the page is laid out anew. What it gives back hands it to the
    /// control that has come in its place: in a field with what is written there and not taken yet, and what is marked in it.
    private func takeKeyboard() -> () -> Void {
        let editor = window?.firstResponder as? NSTextView
        guard let old = editor?.delegate as? NSTextField ?? window?.firstResponder as? NSView, let id = old.identifier,
              old.isDescendant(of: holder) else { return {} }
        let written = writing ? editor?.string : nil, marked = editor?.selectedRange()
        (old as? NSTextField)?.abortEditing()
        return { [weak self] in
            guard let self = self, let new = SettingsController.find(id, like: old, in: self.holder) else { return }
            let field = new as? NSTextField
            if let text = written { field?.stringValue = text }
            self.window?.layoutIfNeeded()
            self.window?.makeFirstResponder(new)
            if let range = marked, let editor = field?.currentEditor(), range.upperBound <= editor.string.utf16.count {
                editor.selectedRange = range
            }
        }
    }

    private static func find(_ id: NSUserInterfaceItemIdentifier, like old: NSView, in view: NSView) -> NSView? {
        if view.identifier == id, type(of: view) == type(of: old) { return view }
        return view.subviews.lazy.compactMap { find(id, like: old, in: $0) }.first
    }

    private func rowView(_ row: SettingRow, _ value: SettingValue?) -> NSView {
        if case .colours(let sets) = row.control { return colours(sets, value) }
        if row.id == "action.defaults", asking { return question() }
        let box = NSView()
        box.translatesAutoresizingMaskIntoConstraints = false

        let label = SettingsLook.label(row.id == "action.update" ? "Condu \(conduVersion)" : row.table == SettingsModel.mutedTable ? row.label : tr(row.label))
        box.addSubview(label)

        var detail: NSTextField?
        var detailText = says(row.id)?.detail ?? tr(row.detail)
        if recording == row.id { detailText = keyHint ?? tr("If nothing happens, macOS or another app has these keys.") }
        if row.id == "action.defaults", let name = kept { detailText = trf("The settings until now are in {}.", name) }
        if !detailText.isEmpty {
            let d = SettingsLook.label(detailText, size: 11.5, weight: .regular, color: recording == row.id && keyHint != nil ? SettingsLook.warn : SettingsLook.quiet, wraps: true)
            box.addSubview(d)
            detail = d
        }

        // On the page that lists the permissions, what there is to do or to know stands at the right.
        let asks = row.table == SettingsModel.permissionTable ? needs[row.id] : nil
        let control = asks.map { $0.button == nil ? needView(row.id, $0) : needButton(row.id, $0.button!) } ?? makeControl(row, value)
        var trailing = box.trailingAnchor
        if let c = control {
            c.translatesAutoresizingMaskIntoConstraints = false
            c.identifier = NSUserInterfaceItemIdentifier(row.id)
            c.setContentCompressionResistancePriority(.required, for: .horizontal)
            // (A button says its own title; a slider stands beside its number.)
            if case .button = row.control {
                if row.table == SettingsModel.mutedTable { c.setAccessibilityLabel("\((c as? NSButton)?.title ?? ""): \(row.label)") }
            } else if asks == nil, row.control != .keys { ((c as? NSStackView)?.views.first ?? c).setAccessibilityLabel(label.stringValue) }
            box.addSubview(c)
            NSLayoutConstraint.activate([
                c.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
                c.centerYAnchor.constraint(equalTo: box.centerYAnchor),
                c.topAnchor.constraint(greaterThanOrEqualTo: box.topAnchor, constant: 8),
            ])
            trailing = c.leadingAnchor
        }

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailing, constant: -12),
        ])
        var lowest: NSView = label
        if let d = detail {
            NSLayoutConstraint.activate([
                d.leadingAnchor.constraint(equalTo: label.leadingAnchor),
                d.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 2),
                d.trailingAnchor.constraint(lessThanOrEqualTo: trailing, constant: -12),
            ])
            lowest = d
        }
        if var line = needs[row.id], asks == nil || asks?.button != nil {
            if asks != nil { line.button = nil }
            let v = needView(row.id, line)
            box.addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: label.leadingAnchor),
                v.topAnchor.constraint(equalTo: lowest.bottomAnchor, constant: 4),
                v.trailingAnchor.constraint(lessThanOrEqualTo: trailing, constant: -12),
            ])
            lowest = v
        }
        lowest.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: lowest === label ? -12 : -10).isActive = true
        return box
    }

    /// Keys that are not set here, close together: what each does, and where.
    private func keyList(_ rows: [SettingRow]) -> NSView {
        let list = NSStackView(views: rows.map { row in
            guard case .fixedKeys(let keys) = row.control else { return NSView() }
            let caps = NSStackView(views: keys.map { KeyCap($0) }), label = SettingsLook.label(tr(row.label), size: 12.5)
            caps.spacing = 4
            let place = SettingsLook.label(row.detail.components(separatedBy: ", ").filter { !$0.isEmpty }.map { tr($0) }.joined(separator: ", "), size: 11.5, color: SettingsLook.quiet)
            place.setContentCompressionResistancePriority(.required, for: .horizontal)
            let left = NSStackView(views: [caps, NSView()])
            left.spacing = 0
            left.widthAnchor.constraint(equalToConstant: 122).isActive = true
            let line = NSStackView(views: [left, label, NSView(), place])
            line.spacing = 8
            line.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
            NSLayoutConstraint.activate([line.heightAnchor.constraint(equalToConstant: 33), line.widthAnchor.constraint(equalToConstant: SettingsController.width)])
            return line
        })
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 0
        list.edgeInsets = NSEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)
        return list
    }

    /// What a version brought, two lines beside each other.
    private func tidings(_ rows: [(title: String, detail: String)]) -> NSView {
        let half = (SettingsController.width - 28 - 20) / 2
        let cells: [NSView] = rows.map { row in
            let title = SettingsLook.label(row.title, size: 12.5, weight: .semibold, wraps: true), words = SettingsLook.label(row.detail, size: 11.5, weight: .regular, color: SettingsLook.quiet, wraps: true)
            let cell = NSStackView(views: [title, words])
            cell.orientation = .vertical
            cell.alignment = .leading
            cell.spacing = 1
            for v in [cell, title, words] { v.widthAnchor.constraint(equalToConstant: half).isActive = true }
            return cell
        }
        let grid = NSStackView(views: stride(from: 0, to: cells.count, by: 2).map { i in
            let line = NSStackView(views: Array(cells[i..<min(i + 2, cells.count)]))
            line.alignment = .top
            line.spacing = 20
            return line
        })
        grid.orientation = .vertical
        grid.alignment = .leading
        grid.spacing = 10
        grid.edgeInsets = NSEdgeInsets(top: 12, left: 14, bottom: 13, right: 14)
        return grid
    }

    /// Asked before all settings go back.
    private func question() -> NSView {
        let ground = GroundView(SettingsLook.warnGround, radius: 16), title = SettingsLook.label(tr("Put all settings back?"), weight: .bold)
        let words = SettingsLook.label(tr("Notes, tasks, the clipboard's history, the calendars you follow and the permissions stay. Your settings as they are now are kept beside config.toml."),
                                       size: 11.5, weight: .regular, color: SettingsLook.quiet, wraps: true)
        let no = PillButton(tr("Cancel")), yes = PillButton(tr("Put them back"), main: true)
        for (b, id) in [(no, "defaults.no"), (yes, "defaults.yes")] {
            b.identifier = NSUserInterfaceItemIdentifier(id)
            b.press(self, #selector(answered(_:)))
        }
        let buttons = NSStackView(views: [no, yes])
        buttons.translatesAutoresizingMaskIntoConstraints = false
        for v in [title, words, buttons] as [NSView] { ground.addSubview(v) }
        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: ground.leadingAnchor, constant: 14), title.topAnchor.constraint(equalTo: ground.topAnchor, constant: 12),
            words.leadingAnchor.constraint(equalTo: title.leadingAnchor), words.trailingAnchor.constraint(equalTo: ground.trailingAnchor, constant: -14),
            words.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 2),
            buttons.trailingAnchor.constraint(equalTo: words.trailingAnchor), buttons.topAnchor.constraint(equalTo: words.bottomAnchor, constant: 10),
            buttons.bottomAnchor.constraint(equalTo: ground.bottomAnchor, constant: -12),
        ])
        return ground
    }

    /// The assistants with their pictures, two beside each other.
    private func assistants(_ rows: [SettingRow], _ values: [String: SettingValue]) -> NSView {
        let cells: [NSView] = rows.map { row in
            let picture = BrandView(AILinks.all.first { $0.id == row.key }?.brand ?? ""), label = SettingsLook.label(row.label), on = SwitchButton(on: values[row.id] == .bool(true))
            on.identifier = NSUserInterfaceItemIdentifier(row.id)
            on.setAccessibilityLabel(row.label)
            on.press(self, #selector(toggled(_:)))
            let cell = NSStackView(views: [picture, label, NSView(), on])
            cell.spacing = 11
            cell.setCustomSpacing(0, after: label)
            cell.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
            NSLayoutConstraint.activate([cell.widthAnchor.constraint(equalToConstant: SettingsController.width / 2), cell.heightAnchor.constraint(equalToConstant: 42)])
            return cell
        }
        let grid = NSStackView(views: stride(from: 0, to: cells.count, by: 2).map { i in
            let line = NSStackView(views: Array(cells[i..<min(i + 2, cells.count)]))
            line.spacing = 0
            return line
        })
        grid.orientation = .vertical
        grid.alignment = .leading
        grid.spacing = 0
        grid.edgeInsets = NSEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)
        return grid
    }

    /// Every set of colours as it looks, six in a line. Those of the user's own come last, under the names they have in the file.
    private func colours(_ sets: [SettingChoice], _ value: SettingValue?) -> NSView {
        guard case .string(let now)? = value else { return NSView() }
        let built = Theme.builtins(wallpaper: wallpaper()), own = store.config.themes.sorted { $0.key < $1.key }
        let all = sets.compactMap { set in built.first { $0.name == set.value }.map { (set.value, tr(set.label), $0.theme) } } + own.map { ($0.key, $0.key, $0.value) }
        let buttons: [NSView] = all.map { name, words, theme in
            let b = SwatchButton(words, theme, on: name == now, evening: name == Theme.wallpaperName)
            b.identifier = NSUserInterfaceItemIdentifier("theme:\(name)")
            b.press(self, #selector(coloursPressed(_:)))
            return b
        }
        let grid = NSStackView()
        grid.orientation = .vertical
        grid.alignment = .leading
        grid.spacing = 8
        grid.edgeInsets = NSEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        for i in stride(from: 0, to: buttons.count, by: 6) {
            let line = NSStackView(views: Array(buttons[i..<min(i + 6, buttons.count)]))
            line.spacing = 2
            grid.addArrangedSubview(line)
        }
        grid.setAccessibilityLabel(tr("The island's colours"))
        return grid
    }

    private func makeControl(_ row: SettingRow, _ value: SettingValue?) -> NSView? {
        // `named` has names of its own, which are not translated. `gone` is what one is called that only the file names.
        func menu(_ choices: [SettingChoice], named: [SettingChoice] = [], gone: String? = nil) -> NSPopUpButton {
            let pop = PillMenu()
            guard case .string(let now)? = value else { return pop }
            // What only the file can name (a theme of the user's own) is shown as it stands there.
            let unknown = (choices + named).contains { $0.value == now } ? [] : [SettingChoice(now, gone ?? now)]
            for (c, title) in choices.map({ ($0, tr($0.label)) }) + (named + unknown).map({ ($0, $0.label) }) {
                // (Not addItem(withTitle:), which takes out an item of the same name: two screens may have one.)
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                item.representedObject = c.value
                pop.menu?.addItem(item)
                if c.value == now { pop.select(item) }
            }
            pop.invalidateIntrinsicContentSize()
            pop.target = self
            pop.action = #selector(chosen(_:))
            return pop
        }
        switch row.control {
        case .toggle:
            let s = SwitchButton(on: value == .bool(true))
            s.press(self, #selector(toggled(_:)))
            return s
        case .choice(let choices):
            return menu(choices)
        case .screen:
            return menu([SettingChoice("", "The main screen")], named: NSScreen.screens.map { SettingChoice(Screens.id($0), $0.localizedName) },
                        gone: tr("A screen that isn't connected"))
        case .slider(let lo, let hi, _, let unit):
            let slider = NSSlider()
            slider.cell = PillSliderCell()
            (slider.minValue, slider.maxValue) = (lo, hi)
            slider.target = self
            slider.action = #selector(slid(_:))
            slider.isContinuous = true
            var number = lo
            if case .number(let n)? = value { number = n }
            slider.doubleValue = number
            slider.widthAnchor.constraint(equalToConstant: 170).isActive = true
            let label = NSTextField(labelWithString: SettingsController.shown(number, unit))
            label.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            label.textColor = SettingsLook.ink
            label.alignment = .right
            label.widthAnchor.constraint(equalToConstant: 56).isActive = true
            slider.identifier = NSUserInterfaceItemIdentifier(row.id)
            let stack = NSStackView(views: [slider, label])
            stack.spacing = 6
            return stack
        case .text(let placeholder):
            let tf = NSTextField()
            tf.font = NSFont.systemFont(ofSize: 12.5)
            tf.bezelStyle = .roundedBezel
            tf.placeholderString = placeholder
            if case .string(let s)? = value { tf.stringValue = s }
            tf.widthAnchor.constraint(equalToConstant: 170).isActive = true
            tf.delegate = self
            return tf
        case .folder(let usual):
            let pop = PillMenu()
            pop.addItem(withTitle: tr(usual))
            pop.lastItem?.representedObject = ""
            if case .string(let path)? = value, !path.isEmpty {
                let item = NSMenuItem(title: (path as NSString).lastPathComponent, action: nil, keyEquivalent: "")
                item.representedObject = path
                pop.menu?.addItem(item)
                pop.select(item)
                pop.toolTip = path
            }
            pop.menu?.addItem(.separator())
            // (The one without a value.)
            pop.menu?.addItem(withTitle: tr("Choose a folder…"), action: nil, keyEquivalent: "")
            pop.invalidateIntrinsicContentSize()
            pop.target = self
            pop.action = #selector(chosen(_:))
            return pop
        case .button(let title):
            let b = PillButton(says(row.id)?.button ?? tr(title), main: row.key == "update" && !brings().isEmpty)
            b.press(self, #selector(clicked(_:)))
            return b
        case .keys:
            guard case .string(let combo)? = value else { return nil }
            let waits = recording == row.id, b = PillButton(waits ? tr("Cancel") : tr("Change"))
            b.identifier = NSUserInterfaceItemIdentifier(row.id + ".change")
            b.setAccessibilityLabel("\(b.title): \(tr(row.label))")
            b.press(self, #selector(changeKey(_:)))
            let caps: [NSView] = waits ? [KeyCap(tr("Press the new keys, or ⌫ for none"), waits: true)]
                : combo.isEmpty ? [SettingsLook.label(tr("None"), size: 12.5, color: SettingsLook.quiet)] : Hotkeys.caps(combo).map { KeyCap($0) }
            let stack = NSStackView(views: caps + [b])
            stack.spacing = 4
            stack.setCustomSpacing(8, after: caps.last!)
            return stack
        case .info, .colours, .fixedKeys:
            return nil
        }
    }

    static func shown(_ n: Double, _ unit: String) -> String {
        // (Nobody counts in thousandths of a second.)
        if unit == "ms" { return trf("{} s", String(format: "%g", locale: Locale(identifier: I18n.shared.lang.rawValue), n / 1000)) }
        return unit.isEmpty ? String(Int(n.rounded())) : "\(Int(n.rounded())) \(unit)"
    }

    // MARK: Changes

    /// Sets a row as the window's controls do. Also the way the tests set one.
    @discardableResult
    public func apply(_ id: String, _ value: SettingValue) -> Bool {
        guard let row = SettingsModel.row(id, store.config), let edit = SettingsModel.edit(row, value, config: store.config) else { return false }
        look(at: id)
        if store.set(table: edit.table, key: edit.key, value: edit.literal) { return true }
        // It didn't come to that: the control shows again what holds.
        refresh()
        return false
    }

    /// The preview shows the island as `id` changes it: open or closed.
    private func look(at id: String) {
        if ["island.expanded_w", "island.expanded_h", "island.radius_expanded"].contains(id) { previewsClosed = false }
        if ["island.idle", "island.radius_collapsed"].contains(id) || id.hasPrefix("island.collapsed_") || id.hasPrefix("island.slim_") { previewsClosed = true }
        preview?.closed = previewsClosed
    }

    @objc private func toggled(_ sender: SwitchButton) {
        guard let id = sender.identifier?.rawValue else { return }
        apply(id, .bool(sender.state == .on))
    }

    @objc private func chosen(_ sender: NSPopUpButton) {
        guard let id = sender.identifier?.rawValue else { return }
        guard let v = sender.selectedItem?.representedObject as? String else { return pickFolder(for: id) }
        apply(id, .string(v))
    }

    /// Presses the button `id` of the page on view; false when it has none. (For the end-to-end tests.)
    func press(button id: String) -> Bool {
        guard let b = SettingsController.find(NSUserInterfaceItemIdentifier(id), in: holder) as? NSButton else { return false }
        b.performClick(nil)
        return true
    }

    private static func find(_ id: NSUserInterfaceItemIdentifier, in view: NSView) -> NSView? {
        view.identifier == id && view is NSControl ? view : view.subviews.lazy.compactMap { find(id, in: $0) }.first
    }

    /// "Choose a folder…" in the row `id`. (Also the way the tests press it.)
    public func pickFolder(for id: String) {
        // Until one is picked the menu shows the folder that holds, and still does when the window is left.
        refresh()
        pickFolder? { [weak self] in self?.apply(id, .string($0.path)) }
    }

    @objc private func slid(_ sender: NSSlider) {
        guard let id = sender.identifier?.rawValue, let row = SettingsModel.row(id, store.config),
              case .slider(_, _, let step, let unit) = row.control else { return }
        let v = (sender.doubleValue / step).rounded() * step
        sender.doubleValue = v
        if let label = (sender.superview as? NSStackView)?.views.last as? NSTextField {
            label.stringValue = SettingsController.shown(v, unit)
        }
        // While it is dragged only the preview follows.
        if dragging() {
            guard let preview = preview, let edit = SettingsModel.edit(row, .number(v), config: store.config) else { return }
            look(at: id)
            preview.config = Config.parse(ConfigEdit.set(store.text, table: edit.table, key: edit.key, value: edit.literal)).0
            return
        }
        apply(id, .number(v))
    }

    @objc private func coloursPressed(_ sender: SwatchButton) {
        guard let id = sender.identifier?.rawValue.split(separator: ":", maxSplits: 1).last else { return }
        apply("theme", .string(String(id)))
        refresh()
    }

    @objc private func signPressed(_ sender: SignButton) {
        if let id = sender.identifier?.rawValue.split(separator: ".").last { select(String(id)) }
    }

    @objc private func previewPressed(_ sender: NSButton) {
        previewsClosed = sender.identifier?.rawValue == "preview.closed"
        fill()
    }

    @objc private func foldPressed(_ sender: NSButton) {
        unfolded.toggle()
        fill()
    }

    /// The sizes go back to what they came with.
    @objc private func backPressed(_ sender: NSButton) {
        let usual = SettingsModel.values(Config()), now = SettingsModel.values(store.config)
        for row in current.boxes.filter(\.folds).flatMap(\.rows) where now[row.id] != usual[row.id] {
            if let v = usual[row.id] { apply(row.id, v) }
        }
        refresh()
    }

    /// "Change" beside a combination of keys, or "Cancel" while a new one is waited for.
    @objc private func changeKey(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue.dropLast(".change".count) else { return }
        recording = recording == String(id) ? nil : String(id)
        fill()
    }

    /// A key was pressed while a new combination is waited for. (Internal: also the way the tests press one.)
    func pressed(_ key: UInt16, _ flags: NSEvent.ModifierFlags) {
        guard let id = recording else { return }
        var new: String?
        switch Hotkeys.pressed(key, flags) {
        case .cancel: break
        case .none: new = ""
        case .hint(let words):
            keyHint = words
            return fill()
        case .combo(let combo):
            let other = id == "search.hotkey" ? store.config.screenshots.hotkey : store.config.search.hotkey, shown = Hotkeys.shown(combo)
            guard Hotkeys.shown(other) != shown, freeKey(combo) else {
                keyHint = Hotkeys.shown(other) == shown ? trf("{} is Condu's other key already.", shown) : trf("{} can't be used: something else has it.", shown)
                return fill()
            }
            new = combo
        }
        recording = nil
        if let new = new { apply(id, .string(new)) }
        fill()
    }

    @objc private func answered(_ sender: NSButton) {
        asking = false
        if sender.identifier?.rawValue == "defaults.yes" { kept = store.reset() }
        refresh()
    }

    @objc private func clicked(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue, let row = SettingsModel.row(id, store.config) else { return }
        if row.key == "defaults" {
            (asking, kept) = (true, nil)
            fill()
        } else if row.table == SettingsModel.mutedTable { apply(id, .bool(false)) } else { onAction?(row.key) }
    }

    public func controlTextDidChange(_ note: Notification) {
        writing = true
    }

    public func controlTextDidEndEditing(_ note: Notification) {
        writing = false
        guard let tf = note.object as? NSTextField, let id = tf.identifier?.rawValue else { return }
        let text = tf.stringValue.trimmingCharacters(in: .whitespaces)
        // Not at once: the page is laid out anew with it, and the keyboard is on its way to the next control.
        soon { [weak self] in self?.apply(id, .string(text)) }
    }

    /// Back from System Settings, say: what the island shows may depend on what was allowed there.
    public func windowDidBecomeKey(_ notification: Notification) {
        preview?.needsDisplay = true
    }

    /// The keys go to another window now: a new combination can't come.
    public func windowDidResignKey(_ notification: Notification) {
        guard recording != nil else { return }
        recording = nil
        fill()
    }

    public func windowWillClose(_ notification: Notification) {
        (recording, asking, kept) = (nil, false, nil)
        window?.makeFirstResponder(nil)
        looks?.invalidate()
        looks = nil
        closed = true
    }
}
