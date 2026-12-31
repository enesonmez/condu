// The island's window and the one view in it. The view draws the island's
// shape and what is in it, into surfaces of its own that its layer shows,
// turns the pointer and keys into presses on what the tabs drew, and holds
// the real text fields the tabs ask for.

import AppKit
import ConduCore
import IOSurface

/// A borderless panel above the menu bar that never activates the app. It
/// takes the keyboard only when a text field in it is clicked.
final class IslandWindow: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 200, height: 32),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isMovable = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        acceptsMouseMovedEvents = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// A panel that becomes key only if needed lets go of its field when it loses the keyboard. It keeps it: macOS' window for
    /// emoji takes the keyboard, and the emoji is to go into that field.
    override func resignKey() {
        becomesKeyOnlyIfNeeded = false
        super.resignKey()
        becomesKeyOnlyIfNeeded = true
    }
}

public enum IslandShape {
    /// The island's outline in a view with the origin at the top left. A
    /// hanging island is square where it meets the top edge, with a curved
    /// shoulder of `shoulder` points on each side; a floating one is round all over.
    public static func path(_ r: Rect, radius: Double, shoulder: Double, hanging: Bool) -> CGPath {
        let p = CGMutablePath()
        guard hanging else {
            let rad = max(0, min(radius, r.w / 2, r.h / 2))
            p.addRoundedRect(in: r.cg, cornerWidth: rad, cornerHeight: rad)
            return p
        }
        let s = max(0, min(shoulder, r.w / 4, r.h))
        let left = r.x + s, right = r.maxX - s
        let rad = max(0, min(radius, (right - left) / 2, r.h - s))
        p.move(to: CGPoint(x: r.x, y: r.y))
        if s > 0 { p.addQuadCurve(to: CGPoint(x: left, y: r.y + s), control: CGPoint(x: left, y: r.y)) }
        p.addLine(to: CGPoint(x: left, y: r.maxY - rad))
        if rad > 0 { p.addQuadCurve(to: CGPoint(x: left + rad, y: r.maxY), control: CGPoint(x: left, y: r.maxY)) }
        p.addLine(to: CGPoint(x: right - rad, y: r.maxY))
        if rad > 0 { p.addQuadCurve(to: CGPoint(x: right, y: r.maxY - rad), control: CGPoint(x: right, y: r.maxY)) }
        p.addLine(to: CGPoint(x: right, y: r.y + s))
        if s > 0 { p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.y), control: CGPoint(x: right, y: r.y)) }
        p.closeSubpath()
        return p
    }
}

/// The line along the island's lower edge that says how far a song, a timer or
/// the time before an event has come. It fills from left to right, so a press on
/// it means the place under the pointer.
public enum IslandEdge {
    /// How tall the strip is that can be dragged: the room every tab leaves free below itself.
    static let strip = 14.0

    static func path(_ r: Rect, radius: Double, shoulder: Double, hanging: Bool) -> CGPath {
        let left = r.x + (hanging ? shoulder : 0), right = r.maxX - (hanging ? shoulder : 0)
        let rad = max(0, min(radius, (right - left) / 2, r.h / 2))
        let p = CGMutablePath()
        p.move(to: CGPoint(x: left, y: r.maxY - rad))
        // As `IslandShape` rounds them.
        if hanging {
            p.addQuadCurve(to: CGPoint(x: left + rad, y: r.maxY), control: CGPoint(x: left, y: r.maxY))
            p.addLine(to: CGPoint(x: right - rad, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: right, y: r.maxY - rad), control: CGPoint(x: right, y: r.maxY))
        } else {
            p.addArc(tangent1End: CGPoint(x: left, y: r.maxY), tangent2End: CGPoint(x: left + rad, y: r.maxY), radius: rad)
            p.addArc(tangent1End: CGPoint(x: right, y: r.maxY), tangent2End: CGPoint(x: right, y: r.maxY - rad), radius: rad)
        }
        return p
    }

    /// Into a context already cut to the island's shape, which leaves the inner half of the stroke.
    static func draw(_ ctx: CGContext, _ edge: EdgeRequest, theme: Theme, _ r: Rect, radius: Double, shoulder: Double, hanging: Bool) {
        let line = path(r, radius: radius, shoulder: shoulder, hanging: hanging)
        let s = hanging ? shoulder : 0
        ctx.saveGState()
        ctx.setLineWidth(edge.action == nil ? 5 : 8)
        ctx.setLineCap(.round)
        ctx.addPath(line)
        ctx.setStrokeColor(theme.text.alpha(0.16).cg)
        ctx.strokePath()
        ctx.clip(to: CGRect(x: r.x + s, y: r.y, width: (r.w - 2 * s) * edge.value, height: r.h))
        ctx.addPath(line)
        ctx.setStrokeColor((edge.color ?? theme.accent).cg)
        ctx.strokePath()
        ctx.restoreGState()
    }

    /// Lets the strip be dragged, when the tab gave the edge something to do.
    static func hit(_ p: Painter, _ layout: IslandLayout) {
        guard let action = p.edge?.action else { return }
        let b = layout.body
        p.hit(Rect(x: b.x, y: b.maxY - strip, w: b.w, h: strip), action, hover: false)
    }
}

/// What the canvas needs from whoever owns it.
protocol CanvasOwner: AnyObject {
    func draw(_ ctx: CGContext, canvas: IslandCanvas)
    func pointerLeft()
    func pointerMoved()
    func pressed(_ press: Press)
    func clickedNothing()
    func scrolled(dy: Double, x: Double, y: Double)
    func key(_ key: Key) -> Bool
    func fieldChanged(_ id: String, _ text: String)
    func fieldCommitted(_ id: String, _ text: String)
    func dragEntered(_ urls: [URL]) -> Bool
    func dragExited()
    func dropped(_ urls: [URL])
    func dragItems(_ action: Action) -> [NSPasteboardWriting]
    func dragOperations(_ action: Action) -> NSDragOperation
    func dragEnded(_ action: Action, operation: NSDragOperation)
}

final class IslandCanvas: NSView, NSTextFieldDelegate, NSTextViewDelegate, NSDraggingSource {
    weak var owner: CanvasOwner?
    /// What can be clicked, in the island's own coordinates, as of the last draw.
    var hits = HitMap()
    /// Where the island's top left is in this view.
    var origin = CGPoint.zero
    private(set) var hovered: Action?
    private(set) var pressedAction: Action?
    private var pressRegion: HitRegion?
    private var pressStart = CGPoint.zero
    private var dragging = false
    private var dragAction: Action?
    /// What the files held over the island were answered when they came.
    private var dropAnswer: NSDragOperation = []

    private var requests: [FieldRequest] = []
    private var fieldViews: [String: NSView] = [:]
    /// The text each field last told its tab, to see when the tab itself changed it.
    private var reported: [String: String] = [:]
    /// What ⌘Z takes back in each text view. The window's own list outlives the views, and ⌘Z then went to one that was gone: a crash.
    private var undos: [String: UndoManager] = [:]
    private var textColor = NSColor.white
    private var subColor = NSColor.gray
    private var accentColor = NSColor.systemTeal

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("not from a nib") }

    /// A draw was asked for since the last one. (AppKit's own `needsDisplay` does not say so for a view with a layer.)
    /// Set by the island alone when the next frame is to show what was asked for.
    var asked = false
    override var needsDisplay: Bool {
        get { super.needsDisplay }
        set {
            if newValue { asked = true }
            super.needsDisplay = newValue
        }
    }

    /// The island is drawn into memory of its own, surfaces which the layer shows. Left to `draw`, macOS keeps the
    /// buffers of its accelerated drawing for a view that is drawn often, on a Retina screen 30 MB with the Task
    /// Manager open (docs/footprint.md).
    ///
    /// A draw takes a surface that is not on its way to the screen: not the one the layer was handed last, and none
    /// the window server still holds. Two taken blindly in turn flickered: while something moved, four draws in
    /// five went into a surface still shown. So there are as many as that takes, and a draw never waits for one
    /// (what can be clicked is found out by drawing); beyond `most`, those nobody holds are let go again.
    private(set) var surfaces: [IOSurface] = []
    private var handed: IOSurface?
    static let most = 4
    /// No surface could be made: AppKit's own way is taken instead.
    private var plain = false
    /// Eight bits each of blue, green, red and alpha ("BGRA"), which Core Graphics draws into and the layer shows as it is.
    private static let format: UInt32 = 0x4247_5241
    private static let pixels = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    override var wantsUpdateLayer: Bool { !plain }

    override func updateLayer() {
        let scale = window?.backingScaleFactor ?? 2
        let w = Int((bounds.width * scale).rounded()), h = Int((bounds.height * scale).rounded())
        guard w > 0, h > 0 else { return }
        if let have = surfaces.first, have.width != w || have.height != h { surfaces = [] }
        var free = surfaces.first { $0 !== handed && !$0.isInUse }
        if free == nil, let made = IOSurface(properties: [.width: w, .height: h, .bytesPerElement: 4, .pixelFormat: IslandCanvas.format]) {
            if let colours = IslandCanvas.space.copyPropertyList() { made.setAttachment(colours, forKey: kIOSurfaceColorSpace as String) }
            surfaces.append(made)
            free = made
        }
        guard let surface = free else {
            plain = true
            layer?.contents = nil
            needsDisplay = true
            return
        }
        if surfaces.count > IslandCanvas.most { surfaces.removeAll { $0 !== surface && $0 !== handed && !$0.isInUse } }
        surface.lock(options: [], seed: nil)
        if let ctx = CGContext(data: surface.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: surface.bytesPerRow,
                               space: IslandCanvas.space, bitmapInfo: IslandCanvas.pixels) {
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
            // As the context AppKit gives this view: in points, counted from the top left.
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: scale, y: -scale)
            owner?.draw(ctx, canvas: self)
        }
        surface.unlock(options: [], seed: nil)
        layer?.contentsScale = scale
        layer?.contents = surface
        handed = surface
        asked = false
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        owner?.draw(ctx, canvas: self)
        asked = false
    }

    // MARK: Pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    private func local(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: p.x - origin.x, y: p.y - origin.y)
    }

    override func mouseEntered(with event: NSEvent) {
        owner?.pointerMoved()
    }

    override func mouseExited(with event: NSEvent) {
        NSCursor.arrow.set()
        setHovered(nil)
        owner?.pointerLeft()
    }

    override func mouseMoved(with event: NSEvent) {
        owner?.pointerMoved()
        shapePointer(event.locationInWindow)
        let p = local(event)
        let region = hits.at(Double(p.x), Double(p.y))
        setHovered(region?.hover == true ? region?.action : nil)
    }

    /// A text field turns the pointer into a text pointer. Beside it nobody turns it back: macOS does so by itself only in
    /// the window of an active app, which this never is, and not when the field goes from under the pointer.
    private func shapePointer(_ inWindow: NSPoint) {
        let over = hitTest(superview?.convert(inWindow, from: nil) ?? inWindow)
        (over is NSTextField || over is NSTextView ? NSCursor.iBeam : .arrow).set()
    }

    private func setHovered(_ action: Action?) {
        guard hovered != action else { return }
        hovered = action
        stirred(waits: action != nil)
        needsDisplay = true
    }

    /// The pointer has stayed where it is for a while: the name of what is under it shows, if it has one (`named`, as of the last draw).
    private(set) var rested = false
    var named = false
    private(set) var rest: Timer?
    static let restS = 0.5

    /// It has moved on, or pressed: no name, until it has stayed again.
    private func stirred(waits: Bool) {
        rest?.invalidate()
        rest = nil
        rested = false
        guard waits else { return }
        rest = Timer.main(IslandCanvas.restS, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.rested = true
            if self.named { self.needsDisplay = true }
        }
    }

    /// Forget what the pointer was on: the island's content has changed.
    func resetPointer() {
        hovered = nil
        stirred(waits: false)
        pressedAction = nil
        pressRegion = nil
    }

    override func mouseDown(with event: NSEvent) {
        let p = local(event)
        pressStart = p
        dragging = false
        guard let region = hits.at(Double(p.x), Double(p.y)), region.action.id != "scroll" else {
            pressRegion = nil
            owner?.clickedNothing()
            return
        }
        pressRegion = region
        pressedAction = region.action
        stirred(waits: false)
        needsDisplay = true
        owner?.pressed(Press(action: region.action, phase: .down, x: Double(p.x), y: Double(p.y), rect: region.rect))
    }

    override func mouseDragged(with event: NSEvent) {
        guard let region = pressRegion else { return }
        let p = local(event)
        if region.draggable, !dragging, hypot(p.x - pressStart.x, p.y - pressStart.y) > 5 {
            beginDrag(region, event)
            return
        }
        owner?.pressed(Press(action: region.action, phase: .drag, x: Double(p.x), y: Double(p.y), rect: region.rect))
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            pressRegion = nil
            pressedAction = nil
            needsDisplay = true
        }
        guard let region = pressRegion, !dragging else { return }
        let p = local(event)
        // A click counts when it ends on what it began on; a drag (a slider) always ends.
        let inside = region.rect.contains(Double(p.x), Double(p.y))
        if inside || !region.hover {
            owner?.pressed(Press(action: region.action, phase: .up, x: Double(p.x), y: Double(p.y), rect: region.rect))
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let p = local(event)
        // A wheel gives lines, a trackpad points.
        let dy = event.hasPreciseScrollingDeltas ? Double(event.scrollingDeltaY) : Double(event.scrollingDeltaY) * 12
        let dx = event.hasPreciseScrollingDeltas ? Double(event.scrollingDeltaX) : Double(event.scrollingDeltaX) * 12
        owner?.scrolled(dy: abs(dx) > abs(dy) ? dx : dy, x: Double(p.x), y: Double(p.y))
    }

    // MARK: Keys

    override func keyDown(with event: NSEvent) {
        if let key = IslandCanvas.key(event), owner?.key(key) == true { return }
        super.keyDown(with: event)
    }

    static func key(_ event: NSEvent) -> Key? {
        switch event.keyCode {
        case 126: return .up
        case 125: return .down
        case 123: return .left
        case 124: return .right
        case 48: return .tab
        case 53: return .escape
        case 36, 76: return .enter(command: event.modifierFlags.contains(.command))
        default: return nil
        }
    }

    // MARK: Text fields

    func setColours(_ theme: Theme) {
        textColor = theme.text.ns
        subColor = theme.subtext.ns
        accentColor = theme.accent.ns
    }

    /// The fields the tab asked for at the last draw. Views are made, moved
    /// and removed afterwards, never while drawing.
    func setFields(_ wanted: [FieldRequest]) {
        var wanted = wanted
        // One draw asks for the keyboard; another may come before the field is there to take it.
        for i in wanted.indices where requests.contains(where: { $0.focus && $0.id == wanted[i].id }) { wanted[i].focus = true }
        // (What stands in a field may be another text though the tab asks for the same: typed and entered in one go,
        // by a program say, with no draw in between, it would stay there.)
        guard wanted != requests || wanted.contains(where: { reported[$0.id] != $0.text }) else { return }
        requests = wanted
        DispatchQueue.main.async { [weak self] in self?.syncFields() }
    }

    func removeFields() {
        requests = []
        syncFields()
    }

    private func syncFields() {
        let ids = Set(requests.map(\.id))
        for (id, view) in fieldViews where !ids.contains(id) {
            if let w = window, let responder = w.firstResponder as? NSView, responder.isDescendant(of: view) {
                w.makeFirstResponder(self)
            }
            view.removeFromSuperview()
            fieldViews[id] = nil
            reported[id] = nil
            undos[id] = nil
            if let w = window { shapePointer(w.mouseLocationOutsideOfEventStream) }
        }
        for request in requests {
            let frame = NSRect(x: origin.x + CGFloat(request.rect.x), y: origin.y + CGFloat(request.rect.y),
                               width: CGFloat(request.rect.w), height: CGFloat(request.rect.h))
            let view = fieldViews[request.id] ?? makeField(request)
            if view.frame != frame {
                view.frame = frame
                // A short text can be clicked beside and below as well.
                ((view as? NSScrollView)?.documentView as? NSTextView)?.minSize = frame.size
            }
            if let tf = view as? NSTextField, tf.placeholderAttributedString?.string != request.placeholder { tf.placeholderAttributedString = placeholder(request) }
            if reported[request.id] != request.text {
                setText(view, request.text)
                reported[request.id] = request.text
            }
            if request.focus, let w = window, let target = editable(view), w.firstResponder !== target,
               !(w.firstResponder is NSTextView && (w.firstResponder as? NSTextView)?.delegate === target) {
                w.makeKey()
                w.makeFirstResponder(target)
            }
        }
        for i in requests.indices { requests[i].focus = false }
    }

    private func editable(_ view: NSView) -> NSView? {
        (view as? NSScrollView)?.documentView ?? view
    }

    private func makeField(_ request: FieldRequest) -> NSView {
        let font = request.style == .large ? Painter.font(request.size, .heavy, round: true) : Painter.font(request.size)
        let view: NSView
        if request.multiline {
            let scroll = NSScrollView()
            scroll.drawsBackground = false
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.scrollerStyle = .overlay
            scroll.borderType = .noBorder
            let tv = NSTextView()
            tv.drawsBackground = false
            tv.isRichText = false
            tv.allowsUndo = true
            tv.font = font
            tv.textColor = textColor
            tv.insertionPointColor = accentColor
            tv.textContainerInset = NSSize(width: 0, height: 0)
            tv.textContainer?.lineFragmentPadding = 0
            tv.isVerticallyResizable = true
            tv.isHorizontallyResizable = false
            tv.autoresizingMask = [.width]
            tv.textContainer?.widthTracksTextView = true
            tv.isAutomaticQuoteSubstitutionEnabled = false
            tv.isAutomaticDashSubstitutionEnabled = false
            tv.delegate = self
            tv.identifier = NSUserInterfaceItemIdentifier(request.id)
            scroll.documentView = tv
            view = scroll
        } else {
            let tf = NSTextField()
            tf.isBordered = false
            tf.drawsBackground = false
            tf.focusRingType = .none
            tf.font = font
            tf.textColor = textColor
            tf.cell?.usesSingleLineMode = true
            tf.cell?.isScrollable = true
            tf.cell?.wraps = false
            tf.placeholderAttributedString = placeholder(request)
            tf.delegate = self
            tf.identifier = NSUserInterfaceItemIdentifier(request.id)
            view = tf
        }
        view.identifier = NSUserInterfaceItemIdentifier(request.id)
        addSubview(view)
        fieldViews[request.id] = view
        return view
    }

    private func placeholder(_ request: FieldRequest) -> NSAttributedString {
        NSAttributedString(string: request.placeholder, attributes: [.foregroundColor: subColor, .font: Painter.font(request.size, request.style == .large ? .medium : .regular)])
    }

    /// The first line with something in it as the title, the rest as the text: the letters only, nothing is written into it.
    /// Called at every key, so only what has the other size is touched: a long note isn't laid out anew.
    private func dress(_ tv: NSTextView) {
        guard let request = requests.first(where: { $0.id == tv.identifier?.rawValue }), request.style == .titled,
              let storage = tv.textStorage, !tv.hasMarkedText() else { return }
        let words = storage.string as NSString
        let first = words.rangeOfCharacter(from: CharacterSet.whitespacesAndNewlines.inverted).location
        let title = words.paragraphRange(for: NSRange(location: first == NSNotFound ? 0 : first, length: 0))
        let large = Painter.font(FieldStyle.titleSize, .heavy, round: true), plain = Painter.font(request.size)
        storage.beginEditing()
        for (range, font) in [(title, large), (NSRange(location: title.upperBound, length: words.length - title.upperBound), plain)] {
            storage.enumerateAttribute(.font, in: range) { had, part, _ in
                if (had as? NSFont)?.pointSize != font.pointSize { storage.addAttribute(.font, value: font, range: part) }
            }
        }
        storage.endEditing()
        let at = tv.selectedRange().location
        let ended = title.length > 0 && at == title.upperBound && words.character(at: title.upperBound - 1) == 10
        tv.typingAttributes[.font] = at > title.upperBound || ended ? plain : large
    }

    private func setText(_ view: NSView, _ text: String) {
        if let tf = view as? NSTextField { tf.stringValue = text } else if let tv = (view as? NSScrollView)?.documentView as? NSTextView {
            tv.string = text
            // What was typed before has no place in another text.
            tv.undoManager?.removeAllActions()
            dress(tv)
        }
    }

    var fieldIDs: [String] { requests.map(\.id) }

    /// Types into a field as the keyboard would (the end-to-end tests).
    func type(_ id: String, _ text: String, commit: Bool) -> Bool {
        guard let view = fieldViews[id] else { return false }
        setText(view, text)
        reported[id] = text
        owner?.fieldChanged(id, text)
        if commit { owner?.fieldCommitted(id, text) }
        return true
    }

    /// Whether one of the fields has the keyboard.
    var hasKeyboard: Bool { window?.isKeyWindow == true && hasField }

    /// Whether one of them has it, or had it when another program took it.
    var hasField: Bool {
        guard let responder = window?.firstResponder as? NSView else { return false }
        return fieldViews.values.contains { responder.isDescendant(of: $0) }
    }

    func controlTextDidChange(_ note: Notification) {
        guard let tf = note.object as? NSTextField, let id = tf.identifier?.rawValue else { return }
        reported[id] = tf.stringValue
        owner?.fieldChanged(id, tf.stringValue)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let id = control.identifier?.rawValue else { return false }
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            reported[id] = control.stringValue
            owner?.fieldCommitted(id, control.stringValue)
            return true
        case #selector(NSResponder.cancelOperation(_:)): return owner?.key(.escape) ?? false
        case #selector(NSResponder.moveUp(_:)): return owner?.key(.up) ?? false
        case #selector(NSResponder.moveDown(_:)): return owner?.key(.down) ?? false
        case #selector(NSResponder.insertTab(_:)): return owner?.key(.tab) ?? false
        default: return false
        }
    }

    func undoManager(for view: NSTextView) -> UndoManager? {
        guard let id = view.identifier?.rawValue else { return nil }
        let own = undos[id] ?? UndoManager()
        undos[id] = own
        return own
    }

    func textDidChange(_ note: Notification) {
        guard let tv = note.object as? NSTextView, let id = tv.identifier?.rawValue else { return }
        dress(tv)
        reported[id] = tv.string
        owner?.fieldChanged(id, tv.string)
    }

    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        selector == #selector(NSResponder.cancelOperation(_:)) ? (owner?.key(.escape) ?? false) : false
    }

    // MARK: Files dragged in

    private func urls(_ info: NSDraggingInfo) -> [URL] {
        (info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        dropAnswer = []
        // What we dragged out ourselves is not taken back in.
        if sender.draggingSource as AnyObject? === self { return [] }
        let files = urls(sender)
        if !files.isEmpty, owner?.dragEntered(files) == true { dropAnswer = .copy }
        return dropAnswer
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard dropAnswer != [] else { return [] }
        let p = convert(sender.draggingLocation, from: nil)
        let region = hits.at(Double(p.x - origin.x), Double(p.y - origin.y))
        setHovered(region?.action)
        return dropAnswer
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        setHovered(nil)
        // What was dragged out of the island itself leaves it open.
        if let source = sender?.draggingSource as AnyObject?, source === self { return }
        owner?.dragExited()
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = urls(sender)
        guard !files.isEmpty else { return false }
        setHovered(nil)
        owner?.dropped(files)
        return true
    }

    // MARK: Things dragged out

    private func beginDrag(_ region: HitRegion, _ event: NSEvent) {
        guard let writers = owner?.dragItems(region.action), !writers.isEmpty else { return }
        dragging = true
        dragAction = region.action
        let frame = NSRect(x: origin.x + CGFloat(region.rect.x), y: origin.y + CGFloat(region.rect.y),
                           width: CGFloat(region.rect.w), height: CGFloat(region.rect.h))
        let ghost = NSImage(size: frame.size, flipped: true) { r in
            NSColor(white: 1, alpha: 0.25).setFill()
            NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8).fill()
            return true
        }
        let items = writers.map { writer -> NSDraggingItem in
            let item = NSDraggingItem(pasteboardWriter: writer)
            item.setDraggingFrame(frame, contents: ghost)
            return item
        }
        beginDraggingSession(with: items, event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        guard let action = dragAction else { return .copy }
        return owner?.dragOperations(action) ?? .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if let action = dragAction { owner?.dragEnded(action, operation: operation) }
        dragAction = nil
        dragging = false
        pressRegion = nil
        pressedAction = nil
        needsDisplay = true
    }
}
