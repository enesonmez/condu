// The Settings window: a normal Mac window with the pages at the left and
// rows of switches, choices and sliders at the right. Every change is written
// straight into config.toml, which the island already watches, so there is no
// "Apply" and nothing to forget.

import AppKit
import ConduCore

public final class SettingsController: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSTextFieldDelegate {
    public let store: ConfigStore
    /// Rows that are something to do ("Show in Finder"): the app carries them out.
    public var onAction: ((String) -> Void)?
    /// "Start when I log in" is a switch of macOS, not only a line in the file.
    public var onLoginItem: ((Bool) -> Bool)?
    public private(set) var window: NSWindow?

    private let pages = SettingsModel.pages()
    private var pageIndex = 0
    private let list = NSTableView()
    private let content = NSStackView()
    private let scroll = NSScrollView()
    private var controls: [String: NSView] = [:]

    public init(store: ConfigStore) {
        self.store = store
    }

    public var isVisible: Bool { window?.isVisible ?? false }

    public func show(page: String? = nil) {
        if window == nil { build() }
        if let page = page, let i = pages.firstIndex(where: { $0.id == page }) { select(i) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    public func close() {
        window?.close()
    }

    /// The settings changed (here or in the file): show what they are now.
    public func refresh() {
        guard window != nil else { return }
        fill()
    }

    // MARK: Building

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 520),
                         styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        w.title = tr("Condu Settings")
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.center()

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("page"))
        column.width = 170
        list.addTableColumn(column)
        list.headerView = nil
        list.rowHeight = 30
        list.dataSource = self
        list.delegate = self
        list.backgroundColor = .clear
        if #available(macOS 11.0, *) { list.style = .sourceList }
        let listScroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 190, height: 520))
        listScroll.documentView = list
        listScroll.drawsBackground = false
        listScroll.hasVerticalScroller = true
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
        content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        controls.removeAll()
        let page = pages[pageIndex]
        let values = SettingsModel.values(store.config)

        let title = NSTextField(labelWithString: tr(page.title))
        title.font = NSFont.systemFont(ofSize: 20, weight: .semibold)
        content.addArrangedSubview(title)
        content.setCustomSpacing(14, after: title)

        for row in page.rows {
            let line = rowView(row, values[row.id])
            content.addArrangedSubview(line)
            line.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -48).isActive = true
        }
        if !store.problems.isEmpty, page.id == "about" {
            let warn = NSTextField(wrappingLabelWithString: tr("config.toml has lines Condu doesn't understand:") + "\n"
                + store.problems.prefix(6).map(\.description).joined(separator: "\n"))
            warn.textColor = .systemOrange
            warn.font = NSFont.systemFont(ofSize: 11)
            content.addArrangedSubview(warn)
        }
    }

    private func rowView(_ row: SettingRow, _ value: SettingValue?) -> NSView {
        let box = NSView()
        box.translatesAutoresizingMaskIntoConstraints = false

        let label = NSTextField(labelWithString: row.id == "action.version" ? "Condu \(conduVersion)" : tr(row.label))
        label.font = NSFont.systemFont(ofSize: 13)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        box.addSubview(label)

        var detail: NSTextField?
        let detailText = row.id == "action.version" ? tr("A Dynamic Island for the Mac. Free and open source.") : tr(row.detail)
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
            box.addSubview(c)
            controls[row.id] = c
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
        if let d = detail {
            NSLayoutConstraint.activate([
                d.leadingAnchor.constraint(equalTo: box.leadingAnchor),
                d.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 2),
                d.trailingAnchor.constraint(lessThanOrEqualTo: trailing, constant: -12),
                d.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            ])
        } else {
            label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11).isActive = true
        }
        return box
    }

    private func makeControl(_ row: SettingRow, _ value: SettingValue?) -> NSView? {
        switch row.control {
        case .toggle:
            let s = NSSwitch()
            s.controlSize = .small
            if case .bool(let on)? = value { s.state = on ? .on : .off }
            s.target = self
            s.action = #selector(toggled(_:))
            return s
        case .choice(let choices):
            let pop = NSPopUpButton(frame: .zero, pullsDown: false)
            pop.controlSize = .small
            pop.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            for c in choices {
                pop.addItem(withTitle: tr(c.label))
                pop.lastItem?.representedObject = c.value
            }
            if case .string(let s)? = value, let i = choices.firstIndex(where: { $0.value == s }) { pop.selectItem(at: i) }
            pop.target = self
            pop.action = #selector(chosen(_:))
            return pop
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
            tf.identifier = NSUserInterfaceItemIdentifier(row.id)
            return tf
        case .button(let title):
            let b = NSButton(title: tr(title), target: self, action: #selector(clicked(_:)))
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
        guard let row = SettingsModel.row(id) else { return false }
        if id == "general.start_at_login", case .bool(let on) = value, let login = onLoginItem, !login(on) {
            refresh()
            return false
        }
        guard let edit = SettingsModel.edit(row, value, config: store.config) else { return false }
        return store.set(table: edit.table, key: edit.key, value: edit.literal)
    }

    private func id(_ sender: NSView) -> String? {
        sender.identifier?.rawValue ?? sender.superview?.identifier?.rawValue
    }

    @objc private func toggled(_ sender: NSSwitch) {
        guard let id = id(sender) else { return }
        apply(id, .bool(sender.state == .on))
    }

    @objc private func chosen(_ sender: NSPopUpButton) {
        guard let id = id(sender), let v = sender.selectedItem?.representedObject as? String else { return }
        apply(id, .string(v))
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
        guard let id = id(sender), let row = SettingsModel.row(id) else { return }
        onAction?(row.key)
    }

    public func controlTextDidEndEditing(_ note: Notification) {
        guard let tf = note.object as? NSTextField, let id = tf.identifier?.rawValue else { return }
        apply(id, .string(tf.stringValue.trimmingCharacters(in: .whitespaces)))
    }

    public func windowWillClose(_ notification: Notification) {
        window?.makeFirstResponder(nil)
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
