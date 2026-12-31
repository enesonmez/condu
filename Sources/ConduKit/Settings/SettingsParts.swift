// What the Settings window is made of: its colours in the Mac's light and dark,
// and the controls in Condu's look. They are AppKit's own (buttons, a menu
// button, a slider) that only draw themselves, so the keyboard, VoiceOver and
// macOS' menus work as in any window.

import AppKit
import ConduCore

/// The window's colours. They change with the Mac's appearance by themselves.
enum SettingsLook {
    private static func pair(_ light: RGBA, _ dark: RGBA) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark.ns : light.ns }
    }

    static let petrol = RGBA(0x0E, 0x26, 0x2B), lime = Theme.defaultAccent
    private static let snow = RGBA(0xF2, 0xFB, 0xFC), onLime = RGBA(0x1C, 0x25, 0x00)

    static let ground = pair(RGBA(0xF3, 0xF6, 0xF4), RGBA(0x14, 0x1B, 0x1C)), side = pair(RGBA(0xE6, 0xED, 0xEA), RGBA(0x1A, 0x24, 0x25))
    static let box = pair(.white, RGBA(0x20, 0x2B, 0x2C)), line = pair(RGBA(12, 34, 34, 0x1A), RGBA(0xFF, 0xFF, 0xFF, 0x17))
    static let ink = pair(RGBA(0x13, 0x20, 0x1F), snow), quiet = pair(RGBA(0x54, 0x69, 0x66), RGBA(0xA9, 0xC2, 0xC6))
    /// The ground of a button or a menu; pressed, a little more of it.
    static let soft = pair(RGBA(12, 34, 34, 0x13), RGBA(0xFF, 0xFF, 0xFF, 0x1A)), pressed = pair(RGBA(12, 34, 34, 0x2B), RGBA(0xFF, 0xFF, 0xFF, 0x33))
    /// A switch that is on and how far a slider has gone, with what lies on it; a switch that is off.
    static let on = pair(RGBA(0x14, 0x5C, 0x64), lime), onKnob = pair(lime, onLime), off = pair(RGBA(12, 34, 34, 0x33), RGBA(0xFF, 0xFF, 0xFF, 0x3D))
    /// The page that is open, in the list of pages.
    static let picked = pair(petrol, lime), onPicked = pair(snow, onLime), pickedSign = pair(lime, onLime)
    static let warn = pair(RGBA(0xA8, 0x50, 0x1A), RGBA(0xFF, 0xA4, 0x5E)), warnGround = pair(RGBA(0xFB, 0xEB, 0xDD), RGBA(0x3A, 0x2A, 0x1C))

    static func label(_ words: String, size: Double = 13, weight: NSFont.Weight = .medium, color: NSColor = ink, wraps: Bool = false) -> NSTextField {
        let t = wraps ? NSTextField(wrappingLabelWithString: words) : NSTextField(labelWithString: words)
        t.font = NSFont.systemFont(ofSize: size, weight: weight)
        t.textColor = color
        if !wraps { t.lineBreakMode = .byTruncatingTail }
        t.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        t.translatesAutoresizingMaskIntoConstraints = false
        return t
    }
}

/// A plain ground in one of the colours above, round at the corners. Its layer has the colour and draws nothing: a page
/// has some twenty of them, and each would keep a picture as large as itself.
final class GroundView: NSView {
    var color: NSColor { didSet { needsDisplay = true } }
    let radius: Double

    init(_ color: NSColor, radius: Double = 0) {
        (self.color, self.radius) = (color, radius)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }

    override var isFlipped: Bool { true }

    override var wantsUpdateLayer: Bool { true }

    // (Called again when the Mac goes from light to dark.)
    override func updateLayer() {
        layer?.backgroundColor = color.cgColor
        layer?.cornerRadius = CGFloat(radius)
    }
}

/// A button that draws itself: `look` paints it, and the ring macOS puts round the one with the keyboard has its shape.
class DrawnButton: NSButton {
    var size: NSSize { NSSize(width: 26, height: 26) }
    var radius: Double { Double(bounds.height) / 2 }
    /// It is on or off, which VoiceOver says too. (macOS leaves that to a button that isn't drawn here.)
    private(set) var holds = false
    /// What the keyboard's ring goes round.
    var core: NSRect { bounds }

    override init(frame: NSRect) {
        super.init(frame: frame)
        title = ""
        isBordered = false
        translatesAutoresizingMaskIntoConstraints = false
        setContentCompressionResistancePriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .horizontal)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }

    override var intrinsicContentSize: NSSize { size }
    override var focusRingMaskBounds: NSRect { core }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: core, xRadius: radius, yRadius: radius).fill() }
    override func draw(_ dirty: NSRect) { look() }
    func look() {}

    func hold(_ on: Bool, _ role: NSAccessibility.Role) {
        setButtonType(.toggle)
        (state, holds) = (on ? .on : .off, true)
        setAccessibilityRole(role)
    }

    override func accessibilityValue() -> Any? { holds ? NSNumber(value: state == .on) : super.accessibilityValue() }

    func press(_ target: AnyObject, _ action: Selector) {
        self.target = target
        self.action = action
    }
}

/// "Look now", "Open", …
final class PillButton: DrawnButton {
    private static let font = NSFont.systemFont(ofSize: 12.5, weight: .semibold)
    /// The one that does what was asked.
    private let main: Bool

    init(_ words: String, main: Bool = false) {
        self.main = main
        super.init(frame: .zero)
        title = words
        font = PillButton.font
    }

    override var size: NSSize { NSSize(width: ceil((title as NSString).size(withAttributes: [.font: PillButton.font]).width) + 26, height: 26) }

    override func look() {
        (main ? SettingsLook.picked : isHighlighted ? SettingsLook.pressed : SettingsLook.soft).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        SettingsLook.words(title, PillButton.font, main ? SettingsLook.onPicked : SettingsLook.ink, in: bounds.insetBy(dx: 12, dy: 0), centred: true)
    }
}

/// A key as it looks on a keyboard; or the place where a new combination is waited for, with a ring round it.
final class KeyCap: NSView {
    private let words: String, waits: Bool
    private static let font = NSFont.systemFont(ofSize: 12.5, weight: .semibold)

    init(_ words: String, waits: Bool = false) {
        (self.words, self.waits) = (words, waits)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityValue(words)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }

    override var intrinsicContentSize: NSSize {
        NSSize(width: max(25, ceil((words as NSString).size(withAttributes: [.font: KeyCap.font]).width) + (waits ? 26 : 15)), height: waits ? 28 : 25)
    }

    override func draw(_ dirty: NSRect) {
        let r = bounds.insetBy(dx: waits ? 1 : 0, dy: waits ? 1 : 0), shape = NSBezierPath(roundedRect: r, xRadius: waits ? 9 : 7, yRadius: waits ? 9 : 7)
        if waits {
            shape.lineWidth = 2
            SettingsLook.on.setStroke()
            shape.stroke()
        } else {
            SettingsLook.soft.setFill()
            shape.fill()
        }
        SettingsLook.words(words, KeyCap.font, SettingsLook.ink, in: bounds, centred: true)
    }
}

/// One of two side by side: which way the preview shows the island.
final class SegmentButton: DrawnButton {
    private static let font = NSFont.systemFont(ofSize: 11.5, weight: .bold)

    init(_ words: String, on: Bool) {
        super.init(frame: .zero)
        title = words
        hold(on, .radioButton)
    }

    override var size: NSSize { NSSize(width: ceil((title as NSString).size(withAttributes: [.font: SegmentButton.font]).width) + 22, height: 22) }

    override func look() {
        if state == .on {
            SettingsLook.lime.ns.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        }
        SettingsLook.words(title, SegmentButton.font, (state == .on ? SettingsLook.petrol : .white).ns, in: bounds, centred: true)
    }
}

/// On or off. macOS' own switch can't be given a colour.
final class SwitchButton: DrawnButton {
    init(on: Bool) {
        super.init(frame: .zero)
        hold(on, .checkBox)
        setAccessibilitySubrole(.switch)
    }

    override var size: NSSize { NSSize(width: 36, height: 21) }

    override func look() {
        let on = state == .on
        (on ? SettingsLook.on : SettingsLook.off).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        (on ? SettingsLook.onKnob : .white).setFill()
        NSBezierPath(ovalIn: NSRect(x: on ? bounds.maxX - 18.5 : 2.5, y: 2.5, width: 16, height: 16)).fill()
    }
}

/// A menu to pick one of several from.
final class PillMenu: NSPopUpButton {
    private static let font = NSFont.systemFont(ofSize: 12.5, weight: .medium)

    init() {
        super.init(frame: .zero, pullsDown: false)
        isBordered = false
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        // (A screen or a theme of the user's own may have a long name.)
        widthAnchor.constraint(lessThanOrEqualToConstant: 260).isActive = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }

    private var words: String { titleOfSelectedItem ?? "" }
    override var intrinsicContentSize: NSSize { NSSize(width: ceil((words as NSString).size(withAttributes: [.font: PillMenu.font]).width) + 38, height: 26) }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds, xRadius: 13, yRadius: 13).fill() }

    override func draw(_ dirty: NSRect) {
        (isHighlighted ? SettingsLook.pressed : SettingsLook.soft).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 13, yRadius: 13).fill()
        SettingsLook.words(words, PillMenu.font, SettingsLook.ink, in: NSRect(x: 12, y: 0, width: bounds.width - 37, height: bounds.height))
        let x = bounds.maxX - 19, y = bounds.midY, down = isFlipped ? 2.0 : -2.0
        let sign = NSBezierPath()
        sign.move(to: NSPoint(x: x, y: y - down))
        sign.line(to: NSPoint(x: x + 4, y: y + down))
        sign.line(to: NSPoint(x: x + 8, y: y - down))
        sign.lineWidth = 1.5
        sign.lineCapStyle = .round
        sign.lineJoinStyle = .round
        SettingsLook.quiet.setStroke()
        sign.stroke()
    }
}

final class PillSliderCell: NSSliderCell {
    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let bar = NSRect(x: rect.minX, y: rect.midY - 2, width: rect.width, height: 4)
        SettingsLook.off.setFill()
        NSBezierPath(roundedRect: bar, xRadius: 2, yRadius: 2).fill()
        SettingsLook.on.setFill()
        NSBezierPath(roundedRect: NSRect(x: bar.minX, y: bar.minY, width: max(4, knobRect(flipped: flipped).midX - bar.minX), height: 4), xRadius: 2, yRadius: 2).fill()
    }

    override func drawKnob(_ knob: NSRect) {
        let r = NSRect(x: knob.midX - 8, y: knob.midY - 8, width: 16, height: 16)
        SettingsLook.box.setFill()
        NSBezierPath(ovalIn: r.insetBy(dx: -2, dy: -2)).fill()
        SettingsLook.on.setFill()
        NSBezierPath(ovalIn: r).fill()
    }
}

/// A set of colours as it looks: its ground, its accent colour in the middle, its name below.
final class SwatchButton: DrawnButton {
    private let theme: Theme
    let words: String
    /// The one that takes its colours from the desktop's picture shows a picture.
    private let evening: Bool

    init(_ words: String, _ theme: Theme, on: Bool, evening: Bool = false) {
        (self.theme, self.words, self.evening) = (theme, words, evening)
        super.init(frame: .zero)
        hold(on, .radioButton)
        setAccessibilityLabel(words)
    }

    override var size: NSSize { NSSize(width: 84, height: 56) }
    override var core: NSRect { NSRect(x: bounds.midX - 17, y: isFlipped ? 4 : bounds.maxY - 38, width: 34, height: 34) }
    override var radius: Double { 17 }

    /// The name, a little smaller in a language where it is long.
    var lettering: NSFont {
        let weight: NSFont.Weight = state == .on ? .bold : .medium
        let sizes = stride(from: 10.5, through: 8.5, by: -0.5).map { NSFont.systemFont(ofSize: $0, weight: weight) }
        return sizes.first { (words as NSString).size(withAttributes: [.font: $0]).width <= size.width } ?? sizes.last!
    }

    override func look() {
        let on = state == .on, c = core
        if on {
            let ring = NSBezierPath(ovalIn: c.insetBy(dx: -3.5, dy: -3.5))
            ring.lineWidth = 2
            SettingsLook.on.setStroke()
            ring.stroke()
        }
        let ground = NSBezierPath(ovalIn: c)
        if evening {
            NSGradient(colors: [RGBA(0x25, 0x35, 0x6B).ns, RGBA(0x7A, 0x4E, 0x8C).ns, RGBA(0x1F, 0x5F, 0x86).ns])?.draw(in: ground, angle: 60)
        } else {
            theme.tint.opaque.ns.setFill()
            ground.fill()
        }
        let rim = NSBezierPath(ovalIn: c.insetBy(dx: 0.5, dy: 0.5))
        SettingsLook.line.setStroke()
        rim.stroke()
        theme.accent.ns.setFill()
        NSBezierPath(ovalIn: c.insetBy(dx: 11, dy: 11)).fill()
        let room = NSRect(x: 0, y: isFlipped ? bounds.maxY - 15 : 0, width: bounds.width, height: 15)
        SettingsLook.words(words, lettering, on ? SettingsLook.ink : SettingsLook.quiet, in: room, centred: true)
    }
}

/// An assistant's own picture, on petrol: some of them are white.
final class BrandView: NSView {
    private let name: String

    init(_ name: String) {
        self.name = name
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }

    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 26, height: 26) }

    override func draw(_ dirty: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = Painter(ctx: ctx, theme: Theme(), live: false), r = Rect(x: 0, y: 0, w: 26, h: 26)
        p.fill(r, SettingsLook.petrol, radius: 8)
        _ = p.brand(name, in: r.inset(dx: 5, dy: 5))
    }
}

/// A tab's sign in the row that stands for the island's own.
final class SignButton: DrawnButton {
    private let sign: NSImage?
    /// The island shows this tab.
    private let shown: Bool

    init(_ tab: PanelID, on: Bool, shown: Bool) {
        sign = tab.symbols.lazy.compactMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }.first?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: on ? .semibold : .regular))
        self.shown = shown
        super.init(frame: .zero)
        hold(on, .radioButton)
        toolTip = tr(tab.title)
        setAccessibilityLabel(tr(tab.title))
    }

    override var size: NSSize { NSSize(width: 33, height: 33) }

    override func look() {
        let on = state == .on
        if on || isHighlighted {
            (on ? SettingsLook.lime : RGBA(0xFF, 0xFF, 0xFF, 0x20)).ns.setFill()
            NSBezierPath(ovalIn: bounds).fill()
        }
        guard let sign = sign else { return }
        // (Drawn in one colour: petrol on lime, else white, and faint where the island doesn't show it.)
        let color = on ? SettingsLook.petrol : RGBA.white.alpha(shown ? 0.95 : 0.35), s = sign.size
        let made = NSImage(size: s, flipped: false) { r in
            sign.draw(in: r)
            color.ns.set()
            r.fill(using: .sourceAtop)
            return true
        }
        made.draw(in: NSRect(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2, width: s.width, height: s.height), from: .zero, operation: .sourceOver,
                  fraction: 1, respectFlipped: true, hints: nil)
    }
}

/// Opens and closes a box that folds. The whole line can be clicked.
final class FoldButton: DrawnButton {
    init(open: Bool) {
        super.init(frame: .zero)
        hold(open, .disclosureTriangle)
    }

    override func look() {
        let c = NSPoint(x: bounds.midX, y: bounds.midY), down = isFlipped ? 2.5 : -2.5
        let sign = NSBezierPath()
        if state == .on {
            sign.move(to: NSPoint(x: c.x - 5, y: c.y - down))
            sign.line(to: NSPoint(x: c.x, y: c.y + down))
            sign.line(to: NSPoint(x: c.x + 5, y: c.y - down))
        } else {
            sign.move(to: NSPoint(x: c.x - 2.5, y: c.y - 5))
            sign.line(to: NSPoint(x: c.x + 2.5, y: c.y))
            sign.line(to: NSPoint(x: c.x - 2.5, y: c.y + 5))
        }
        sign.lineWidth = 1.8
        sign.lineCapStyle = .round
        sign.lineJoinStyle = .round
        SettingsLook.quiet.setStroke()
        sign.stroke()
    }
}

/// A line that does what its button does wherever it is clicked.
final class ClickableRow: NSView {
    weak var button: NSButton?
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { button?.performClick(nil) }
    }
}

/// A page's line in the list at the left; the open one stands in a capsule.
final class PageRow: NSTableRowView {
    // (A line that is just made has no cell yet, and macOS stops the app that asks for it.)
    override var isSelected: Bool { didSet { subviews.lazy.compactMap { $0 as? PageCell }.first?.on = isSelected } }
    // (While the list has the keyboard AppKit would paint what stands in the open line white.)
    override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }
    override func drawSelection(in dirty: NSRect) {
        SettingsLook.picked.setFill()
        let r = bounds.insetBy(dx: 12, dy: 2)
        NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2).fill()
    }
}

final class PageCell: NSTableCellView {
    private let sign = NSImageView(), label = SettingsLook.label("")
    /// The widest a page's name may be, written as it is while the page is open.
    static let room = 138.0
    static func lettering(_ on: Bool) -> NSFont { NSFont.systemFont(ofSize: 13, weight: on ? .semibold : .medium) }
    var on = false {
        didSet {
            sign.contentTintColor = on ? SettingsLook.pickedSign : SettingsLook.quiet
            label.textColor = on ? SettingsLook.onPicked : SettingsLook.ink
            label.font = PageCell.lettering(on)
        }
    }

    init(_ page: SettingsPage) {
        super.init(frame: .zero)
        sign.image = NSImage(systemSymbolName: page.symbol, accessibilityDescription: nil)
        sign.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        sign.translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = tr(page.title)
        addSubview(sign)
        addSubview(label)
        textField = label
        NSLayoutConstraint.activate([
            sign.centerXAnchor.constraint(equalTo: leadingAnchor, constant: 30), sign.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 46), label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.widthAnchor.constraint(lessThanOrEqualToConstant: PageCell.room + 4),
        ])
        on = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a file") }
}

extension SettingsLook {
    /// One line of words, in the middle of the height of `r`; what doesn't fit ends in "…".
    static func words(_ s: String, _ font: NSFont, _ color: NSColor, in r: NSRect, centred: Bool = false) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        style.alignment = centred ? .center : .natural
        let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
        let h = ceil(a.size().height)
        a.draw(with: NSRect(x: r.minX, y: r.midY - h / 2, width: r.width, height: h), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}

private extension RGBA {
    /// As it is where nothing shows through.
    var opaque: RGBA { RGBA(r, g, b) }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
