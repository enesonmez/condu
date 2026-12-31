// The Settings window: a normal Mac window with the pages at the left and
// rows of switches, choices and sliders at the right. Every change is written
// straight into config.toml, which the island already watches, so there is no
// "Apply" and nothing to forget.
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

    private let pages = SettingsModel.pages()
    private var pageIndex = 0 {
        // Something half written on the page that is left counts as finished. The next one is read from its top.
        willSet {
            guard newValue != pageIndex else { return }
            window?.endEditing(for: nil)
            scroll.documentView?.scroll(.zero)
        }
    }
    /// The rows of the page on view.
    private var rows: [SettingRow] { SettingsModel.pages(store.config)[pageIndex].rows }
    private let list = NSTableView()
    private let content = NSStackView()
    private let scroll = NSScrollView()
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
    /// Which page is on view.
    var page: String { pages[pageIndex].id }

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
        if let page = page, let i = pages.firstIndex(where: { $0.id == page }) { select(i) }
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
        select(pageIndex)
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
        for row in rows { out[row.id] = SettingsModel.line(row, values[row.id], permission) }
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
        guard needs[id]?.button != nil, let need = SettingsModel.row(id)?.needs else { return }
        onPermission?(need)
    }

    /// "✓ Accessibility is allowed", or what is missing and the button for it.
    private func needView(_ id: String, _ line: NeedLine) -> NSView {
        let names: [NeedLine.Mark: (String, NSColor)] = [.good: ("checkmark.circle.fill", .systemGreen), .missing: ("exclamationmark.triangle.fill", .systemOrange),
                                                         .plain: ("info.circle", .secondaryLabelColor)]
        let (symbol, colour) = names[line.mark] ?? ("info.circle", .secondaryLabelColor)
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 11, weight: .regular)
        icon.contentTintColor = colour
        icon.setContentHuggingPriority(.required, for: .horizontal)
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        let text = NSTextField(wrappingLabelWithString: line.text)
        text.font = NSFont.systemFont(ofSize: 11)
        text.textColor = line.mark == .missing ? .labelColor : .secondaryLabelColor
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        var views: [NSView] = [icon, text]
        if let title = line.button {
            let b = NSButton(title: title, target: self, action: #selector(needPressed(_:)))
            b.controlSize = .small
            b.bezelStyle = .rounded
            b.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            b.identifier = NSUserInterfaceItemIdentifier(id)
            b.setContentCompressionResistancePriority(.required, for: .horizontal)
            b.setContentHuggingPriority(.required, for: .horizontal)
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
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 520),
                         styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        w.title = tr("Condu Settings")
        w.isReleasedWhenClosed = false
        w.delegate = self
        // The controls are made anew with every change: Tab has to find the new ones.
        w.autorecalculatesKeyViewLoop = true
        w.center()

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("page"))
        column.width = 170
        list.addTableColumn(column)
        list.headerView = nil
        list.rowHeight = 30
        list.dataSource = self
        list.delegate = self
        list.backgroundColor = .clear
        list.style = .sourceList
        let listScroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 190, height: 520))
        listScroll.documentView = list
        listScroll.drawsBackground = false
        listScroll.hasVerticalScroller = true
        listScroll.autohidesScrollers = true
        listScroll.autoresizingMask = [.height]

        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 0
        content.edgeInsets = NSEdgeInsets(top: 16, left: 24, bottom: 20, right: 24)
        content.translatesAutoresizingMaskIntoConstraints = false
        let clip = FlippedView()
        clip.translatesAutoresizingMaskIntoConstraints = false
        clip.addSubview(content)
        scroll.frame = NSRect(x: 190, y: 0, width: 530, height: 520)
        scroll.autoresizingMask = [.width, .height]
        scroll.documentView = clip
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        NSLayoutConstraint.activate([
            clip.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            content.topAnchor.constraint(equalTo: clip.topAnchor),
            content.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: clip.bottomAnchor),
        ])

        let root = NSView(frame: NSRect(x: 0, y: 0, width: 720, height: 520))
        let side = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 190, height: 520))
        side.material = .sidebar
        side.blendingMode = .behindWindow
        side.autoresizingMask = [.height]
        side.addSubview(listScroll)
        root.addSubview(side)
        root.addSubview(scroll)
        w.contentView = root
        window = w
        list.reloadData()
        select(pageIndex)
    }

    private func select(_ i: Int) {
        pageIndex = clamp(i, 0, pages.count - 1)
        list.selectRowIndexes(IndexSet(integer: pageIndex), byExtendingSelection: false)
        fill()
    }

    public func numberOfRows(in tableView: NSTableView) -> Int { pages.count }

    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let page = pages[row]
        let cell = NSTableCellView()
        let icon = NSImageView(frame: NSRect(x: 4, y: 6, width: 18, height: 18))
        icon.image = NSImage(systemSymbolName: page.symbol, accessibilityDescription: nil)
        icon.contentTintColor = .controlAccentColor
        let label = NSTextField(labelWithString: tr(page.title))
        label.frame = NSRect(x: 28, y: 6, width: 140, height: 18)
        label.lineBreakMode = .byTruncatingTail
        cell.addSubview(icon)
        cell.addSubview(label)
        return cell
    }

    public func tableViewSelectionDidChange(_ notification: Notification) {
        guard list.selectedRow >= 0, list.selectedRow != pageIndex else { return }
        pageIndex = list.selectedRow
        fill()
    }

    /// Lays out the open page's rows with the values the config has now.
    private func fill() {
        let giveBack = takeKeyboard()
        defer { giveBack() }
        content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let page = pages[pageIndex]
        needs = lines()
        let values = SettingsModel.values(store.config)

        let title = NSTextField(labelWithString: page.id == "news" ? trf("New in Condu {}", News.version) : tr(page.title))
        title.font = NSFont.systemFont(ofSize: 20, weight: .semibold)
        content.addArrangedSubview(title)
        content.setCustomSpacing(14, after: title)
        let problems = store.problems.prefix(6).map { "\n" + $0.description }.joined()
        if store.stuck {
            warn(tr("config.toml can't be read as it is. Your settings stay as they were, and none can be changed until it is mended.")
                + problems)
        } else if store.shut {
            warn(tr("config.toml can't be written to"))
        }

        for row in rows {
            let line = rowView(row, values[row.id])
            content.addArrangedSubview(line)
            line.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -48).isActive = true
        }
        if !store.stuck, !problems.isEmpty, page.id == "about" { warn(tr("config.toml has lines Condu doesn't understand:") + problems) }
    }

    private func warn(_ words: String) {
        let label = NSTextField(wrappingLabelWithString: words)
        label.textColor = .systemOrange
        label.font = NSFont.systemFont(ofSize: 11)
        content.addArrangedSubview(label)
        label.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -48).isActive = true
    }

    /// Takes the keyboard from the control that has it, before the page is laid out anew. What it gives back hands it to the
    /// control that has come in its place: in a field with what is written there and not taken yet, and what is marked in it.
    private func takeKeyboard() -> () -> Void {
        let editor = window?.firstResponder as? NSTextView
        guard let old = editor?.delegate as? NSTextField ?? window?.firstResponder as? NSView, let id = old.identifier,
              old.isDescendant(of: content) else { return {} }
        let written = writing ? editor?.string : nil, marked = editor?.selectedRange()
        (old as? NSTextField)?.abortEditing()
        return { [weak self] in
            guard let self = self, let new = SettingsController.find(id, like: old, in: self.content) else { return }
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
        let box = NSView()
        box.translatesAutoresizingMaskIntoConstraints = false

        let label = NSTextField(labelWithString: row.id == "action.version" ? "Condu \(conduVersion)"
            : row.table == SettingsModel.mutedTable ? row.label : tr(row.label))
        label.font = NSFont.systemFont(ofSize: 13)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        box.addSubview(label)

        var detail: NSTextField?
        let detailText = row.id == "action.version" ? tr("A Dynamic Island for the Mac. Free and open source.")
            : says(row.id)?.detail ?? tr(row.detail)
        if !detailText.isEmpty {
            let d = NSTextField(wrappingLabelWithString: detailText)
            d.font = NSFont.systemFont(ofSize: 11)
            d.textColor = .secondaryLabelColor
            d.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(d)
            detail = d
        }

        let control = makeControl(row, value)
        var trailing = box.trailingAnchor
        if let c = control {
            c.translatesAutoresizingMaskIntoConstraints = false
            c.identifier = NSUserInterfaceItemIdentifier(row.id)
            // (A button says its own title; a slider stands beside its number.)
            if case .button = row.control {} else { ((c as? NSStackView)?.views.first ?? c).setAccessibilityLabel(label.stringValue) }
            box.addSubview(c)
            NSLayoutConstraint.activate([
                c.trailingAnchor.constraint(equalTo: box.trailingAnchor),
                c.centerYAnchor.constraint(equalTo: label.centerYAnchor),
            ])
            trailing = c.leadingAnchor
        }

        let rule = NSBox()
        rule.boxType = .separator
        rule.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(rule)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            label.topAnchor.constraint(equalTo: box.topAnchor, constant: 11),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailing, constant: -12),
            rule.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: box.bottomAnchor),
        ])
        var lowest: NSView = label
        if let d = detail {
            NSLayoutConstraint.activate([
                d.leadingAnchor.constraint(equalTo: box.leadingAnchor),
                d.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 2),
                d.trailingAnchor.constraint(lessThanOrEqualTo: trailing, constant: -12),
            ])
            lowest = d
        }
        if let line = needs[row.id] {
            let v = needView(row.id, line)
            box.addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: box.leadingAnchor),
                v.topAnchor.constraint(equalTo: lowest.bottomAnchor, constant: 5),
                v.trailingAnchor.constraint(lessThanOrEqualTo: box.trailingAnchor),
            ])
            lowest = v
        }
        lowest.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: lowest === label ? -11 : -10).isActive = true
        return box
    }

    private func makeControl(_ row: SettingRow, _ value: SettingValue?) -> NSView? {
        // `named` has names of its own, which are not translated. `gone` is what one is called that only the file names.
        func menu(_ choices: [SettingChoice], named: [SettingChoice] = [], gone: String? = nil) -> NSPopUpButton {
            let pop = NSPopUpButton(frame: .zero, pullsDown: false)
            pop.controlSize = .small
            pop.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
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
            // (A screen or a theme of the user's own may have a long name.)
            pop.widthAnchor.constraint(lessThanOrEqualToConstant: 260).isActive = true
            pop.target = self
            pop.action = #selector(chosen(_:))
            return pop
        }
        switch row.control {
        case .toggle:
            let s = NSSwitch()
            s.controlSize = .small
            if case .bool(let on)? = value { s.state = on ? .on : .off }
            s.target = self
            s.action = #selector(toggled(_:))
            return s
        case .choice(let choices):
            return menu(choices)
        case .screen:
            return menu([SettingChoice("", "The main screen")], named: NSScreen.screens.map { SettingChoice(Screens.id($0), $0.localizedName) },
                        gone: tr("A screen that isn't connected"))
        case .slider(let lo, let hi, _, let unit):
            let slider = NSSlider(value: 0, minValue: lo, maxValue: hi, target: self, action: #selector(slid(_:)))
            slider.controlSize = .small
            slider.isContinuous = false
            var number = lo
            if case .number(let n)? = value { number = n }
            slider.doubleValue = number
            slider.widthAnchor.constraint(equalToConstant: 150).isActive = true
            let label = NSTextField(labelWithString: SettingsController.shown(number, unit))
            label.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            label.textColor = .secondaryLabelColor
            label.alignment = .right
            label.widthAnchor.constraint(equalToConstant: 56).isActive = true
            slider.identifier = NSUserInterfaceItemIdentifier(row.id)
            let stack = NSStackView(views: [slider, label])
            stack.spacing = 6
            return stack
        case .text(let placeholder):
            let tf = NSTextField()
            tf.controlSize = .small
            tf.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            tf.placeholderString = placeholder
            if case .string(let s)? = value { tf.stringValue = s }
            tf.widthAnchor.constraint(equalToConstant: 170).isActive = true
            tf.delegate = self
            return tf
        case .folder(let usual):
            let pop = NSPopUpButton(frame: .zero, pullsDown: false)
            pop.controlSize = .small
            pop.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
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
            pop.widthAnchor.constraint(lessThanOrEqualToConstant: 220).isActive = true
            pop.target = self
            pop.action = #selector(chosen(_:))
            return pop
        case .button(let title):
            let b = NSButton(title: says(row.id)?.button ?? tr(title), target: self, action: #selector(clicked(_:)))
            b.controlSize = .small
            b.bezelStyle = .rounded
            return b
        case .info:
            return nil
        }
    }

    static func shown(_ n: Double, _ unit: String) -> String {
        unit.isEmpty ? String(Int(n.rounded())) : "\(Int(n.rounded())) \(unit)"
    }

    // MARK: Changes

    /// Sets a row as the window's controls do. Also the way the tests set one.
    @discardableResult
    public func apply(_ id: String, _ value: SettingValue) -> Bool {
        guard let row = SettingsModel.row(id, store.config), let edit = SettingsModel.edit(row, value, config: store.config) else { return false }
        if store.set(table: edit.table, key: edit.key, value: edit.literal) { return true }
        // It didn't come to that: the control shows again what holds.
        refresh()
        return false
    }

    @objc private func toggled(_ sender: NSSwitch) {
        guard let id = sender.identifier?.rawValue else { return }
        apply(id, .bool(sender.state == .on))
    }

    @objc private func chosen(_ sender: NSPopUpButton) {
        guard let id = sender.identifier?.rawValue else { return }
        guard let v = sender.selectedItem?.representedObject as? String else { return pickFolder(for: id) }
        apply(id, .string(v))
    }

    /// "Choose a folder…" in the row `id`. (Also the way the tests press it.)
    public func pickFolder(for id: String) {
        // Until one is picked the menu shows the folder that holds, and still does when the window is left.
        refresh()
        pickFolder? { [weak self] in self?.apply(id, .string($0.path)) }
    }

    @objc private func slid(_ sender: NSSlider) {
        guard let id = sender.identifier?.rawValue, let row = SettingsModel.row(id),
              case .slider(_, _, let step, let unit) = row.control else { return }
        let v = (sender.doubleValue / step).rounded() * step
        sender.doubleValue = v
        if let label = (sender.superview as? NSStackView)?.views.last as? NSTextField {
            label.stringValue = SettingsController.shown(v, unit)
        }
        apply(id, .number(v))
    }

    @objc private func clicked(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue, let row = SettingsModel.row(id) else { return }
        onAction?(row.key)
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

    public func windowWillClose(_ notification: Notification) {
        window?.makeFirstResponder(nil)
        looks?.invalidate()
        looks = nil
        closed = true
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
