// The island: which screen it is on, whether it is hidden, closed or open,
// how it moves between sizes, and what is drawn in it. One of these exists,
// on the main thread. The rules it follows are in ConduCore (Placement,
// PresenceRules, PopupQueue); this is where they meet AppKit.

import AppKit
import ConduCore

public final class IslandController: NSObject, PanelHost, CanvasOwner {
    public let store: ConfigStore
    public let services: Services
    public var gate: FileGate { store.gate }
    public var config: Config { store.config }
    public private(set) var theme = Theme()

    let window = IslandWindow()
    let canvas = IslandCanvas(frame: .zero)
    private let blur = NSVisualEffectView()
    let bars = RhythmBars()

    // Where and how large.
    private var nsScreen: NSScreen?
    public private(set) var screen = ScreenInfo(id: "", width: 1440, height: 900)
    public private(set) var size = SizeClass.idle
    public private(set) var layout: IslandLayout
    /// The window's rectangle on the screen, from its top left.
    private var windowRect = Rect.zero
    /// Where the screen it was last placed on is among the screens.
    var placedOn = NSRect.zero
    private var anim = ShapeAnim()
    private var ticker: Timer?
    private var lastFrame = 0.0
    private var frameDt = 0.0
    /// The open island's tab as a picture while the island moves (`MovingContent`), and what the pointer was on then.
    private var pictured: (image: CGImage, painter: Painter, hovered: Action?, pressed: Action?)?
    /// Shows that picture above the canvas, so that fading it in and cutting it to the island's shape is the
    /// window server's work: drawn into the canvas in every frame, it was most of what an opening cost (docs/footprint.md).
    let picture = CALayer()
    private let pictureShape = CAShapeLayer()
    /// How many frames showed that picture instead of having the tab draw (the tests look).
    private(set) var keptFrames = 0

    // What is going on.
    public private(set) var isOpen = false
    public private(set) var paused = false
    /// Out of sight while macOS takes a picture of the screen.
    private var aside = false
    public private(set) var fullscreen = false
    /// Tests say whether an app is fullscreen, and whether the Mac is locked, instead of looking.
    var fullscreenOverride: Bool?
    var lockedOverride: Bool?
    var emojiOverride: NSRect??
    /// What the menu bar shows (the front app's menus, the icons), which the closed island leaves free; tests say it.
    private var taken: [Rect] = []
    var takenOverride: [Rect]?
    var seesIcons = true
    private(set) var menuBarLooks = 0
    private var looksSoon = false
    /// macOS telling when the menu bar's icons move, and whose window they are in (macOS 27, with Accessibility).
    private var menuBarWatch: (drawer: pid_t, observer: AXObserver)?
    /// An emoji was being picked for a field when it was last looked.
    private var pickingEmoji = false
    private var popups = PopupQueue()
    private var popupTimer: Timer?
    private var rangAt: UInt64?
    private(set) var pointerInside = false
    private var dwell = HoverDwell()
    private var openTimer: Timer?
    private var closeTimer: Timer?
    private var clockTimer: Timer?
    private var clockNotices: [NSObjectProtocol] = []
    private var displaysSleep = false
    private var othersSession = false
    private var toldView = (away: false, onView: true)
    /// The menu bar moved while that couldn't matter.
    private var menuBarDue = false
    private var followTimer: Timer?
    private var outsideClicks: [Any] = []
    private(set) var focusNext: String?
    private var draggingIn = false {
        didSet { if !draggingIn { panels.values.forEach { $0.filesHeld = false } } }
    }
    private(set) var wallpaperTheme: Theme?
    private var needsRelayout = false

    // The tabs.
    private var panels: [PanelID: Panel] = [:]
    public private(set) var active = PanelID.music {
        didSet { if active != oldValue, started { keepState() } }
    }
    /// A page of Condu's own, in front of the tab: it belongs to none (`OwnPages.swift`). Only while the island is open.
    private(set) var page: Panel?
    /// The page of the first start, as long as it waits to be answered: every opening that asks for no tab brings it.
    private(set) var first: Panel?
    private var front: Panel? { page ?? panels[active] }
    /// The newer Condu the user was told of last.
    private(set) var told: String?
    private var tabScroll = 0.0
    private var started = false
    private var kept: Kept<IslandState> { Kept("state.json", gate: gate) }
    /// Makes the page a popup about a newer Condu leads to; nil when there is none (any more).
    var updatePage: (() -> Panel?)?
    /// Opens a page of Settings: a popup may lead there.
    var openSettings: ((String) -> Void)?
    /// Tests take what would be opened (links, apps, files) instead of opening it.
    var openHook: ((String) -> Void)?

    public init(store: ConfigStore, services: Services = Services()) {
        self.store = store
        self.services = services
        layout = Placement.layout(screen, store.config.island, .idle)
        super.init()

        canvas.owner = self
        canvas.autoresizingMask = [.width, .height]
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.masksToBounds = true
        let root = NSView(frame: window.contentLayoutRect)
        root.wantsLayer = true
        root.autoresizesSubviews = true
        root.addSubview(blur)
        canvas.frame = root.bounds
        root.addSubview(canvas)
        root.layer?.addSublayer(bars.layer)
        picture.zPosition = 5   // above the canvas and its text fields, below the bars
        picture.isHidden = true
        picture.mask = pictureShape
        root.layer?.addSublayer(picture)
        window.contentView = root

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(environmentChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        nc.addObserver(self, selector: #selector(menuBarMoved), name: Screens.menuBarMoved, object: nil)
        nc.addObserver(self, selector: #selector(resignedKey), name: NSWindow.didResignKeyNotification, object: window)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(environmentChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        // (Also how the Mac being locked and unlocked is told: the login window comes to the front and goes.)
        ws.addObserver(self, selector: #selector(environmentChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        ws.addObserver(self, selector: #selector(motionChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(appearanceChanged), name: NSNotification.Name("AppleColorPreferencesChangedNotification"), object: nil,
            suspensionBehavior: .deliverImmediately)
        // A timer stands still while the Mac sleeps, and knows nothing of a clock set by hand.
        let jumped: (Notification) -> Void = { [weak self] _ in self?.timeJumped() }
        clockNotices = [nc.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main, using: jumped),
                        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: jumped)]
        for (name, change): (NSNotification.Name, (IslandController) -> Void) in [
            (NSWorkspace.screensDidSleepNotification, { $0.displaysSleep = true }), (NSWorkspace.screensDidWakeNotification, { $0.displaysSleep = false }),
            (NSWorkspace.sessionDidResignActiveNotification, { $0.othersSession = true }), (NSWorkspace.sessionDidBecomeActiveNotification, { $0.othersSession = false }),
        ] {
            clockNotices.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self = self, self.e2ePointer == nil else { return }
                change(self)
                self.viewMayHaveChanged()
            })
        }
    }

    deinit {
        for centre in [NotificationCenter.default, NSWorkspace.shared.notificationCenter] {
            centre.removeObserver(self)
            clockNotices.forEach(centre.removeObserver)
        }
        DistributedNotificationCenter.default().removeObserver(self)
    }

    // MARK: Starting and stopping

    public func start() {
        let state = kept.load(IslandState()), last = PanelID(rawValue: state.tab)
        told = state.told
        active = last.flatMap { config.panelOrder.contains($0) ? $0 : nil } ?? config.panelOrder.first ?? .music
        started = true
        syncPanels()
        refreshTheme()
        lookAround(animated: false)
        scheduleClock()
    }

    /// Notes that this version runs on this data now, and gives what was there before.
    func noteVersion() -> IslandState {
        let before = kept.load(IslandState())
        if before.version != conduVersion { kept.save(IslandState(tab: before.tab, version: conduVersion, choosing: before.choosing, told: before.told)) }
        return before
    }

    private func keepState() {
        kept.save(IslandState(tab: active.rawValue, version: conduVersion, choosing: first == nil ? nil : true, told: told))
    }

    /// The user is told of this newer Condu now, and not again.
    func tell(of version: String) {
        told = version
        keepState()
    }

    /// Condu's first start on this data, or one after it while the tabs still wait to be chosen.
    func greet() {
        first = FirstPage(host: self) { [weak self] in
            guard let self = self else { return }
            self.answered()
            self.bring(self.active)
            self.canvas.needsDisplay = true
        }
        keepState()
        show(FirstPage.popup)
    }

    private func answered() {
        first = nil
        keepState()
    }

    public func shutdown() {
        if isOpen { front?.closed() }
        panels.values.forEach { $0.stop() }
        panels.removeAll()
        started = false
        [ticker, popupTimer, openTimer, closeTimer, clockTimer, followTimer].forEach { $0?.invalidate() }
        outsideClicks.forEach(NSEvent.removeMonitor)
        watchMenuBar(nil)
        window.orderOut(nil)
    }

    /// Makes the tabs that are switched on and drops the ones switched off.
    private func syncPanels() {
        let wanted = config.panelOrder
        for (id, p) in panels where !wanted.contains(id) {
            if isOpen, id == active, page == nil { p.closed() }
            p.stop()
            panels[id] = nil
        }
        for id in wanted where panels[id] == nil {
            let p = PanelFactory.make(id, self)
            panels[id] = p
            p.start()
        }
        guard !wanted.contains(active) else { return }
        // (Behind a page of Condu's own nobody sees the tab change.)
        if page == nil { bring(wanted.first ?? .music) } else { active = wanted.first ?? .music }
    }

    /// Puts another tab in front, or a page of Condu's own. What is seen is told that it is opened or closed.
    private func bring(_ tab: PanelID, page own: Panel? = nil) {
        if isOpen {
            front?.closed()
            canvas.removeFields()
            canvas.resetPointer()
        }
        page = own
        active = tab
        if isOpen { front?.opened() }
    }

    public func panel(_ id: PanelID) -> Panel? { panels[id] }

    public func configChanged() {
        I18nLoader.apply(config)
        syncPanels()
        panels.values.forEach { $0.configChanged() }
        refreshTheme()
        lookAround(animated: true)
    }

    // MARK: Screen, theme, presence

    @objc func environmentChanged() {
        // Windows are still moving when the notice comes: look once they have settled.
        guard !needsRelayout else { return }
        needsRelayout = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self else { return }
            self.needsRelayout = false
            self.lookAround(animated: true)
        }
    }

    /// Finds the island's place anew. What hid it may be over: then a popup that waited begins.
    func lookAround(animated: Bool) {
        // Locked, nobody sees what an open tab goes on measuring or playing.
        if isOpen, locked { collapse() }
        // (Should macOS not have said that the displays are on again.)
        if displaysSleep, e2ePointer == nil, CGDisplayIsAsleep(CGMainDisplayID()) == 0 { displaysSleep = false }
        pickScreen()
        scheduleFollow()
        lookAtMenuBar()
        relayout(animated: animated)
        advancePopups()
        viewMayHaveChanged()
    }

    // MARK: Whether anybody looks

    public var away: Bool { displaysSleep || othersSession }
    public var onView: Bool { !away && presence == .normal }

    /// Posted when `away` changed, for what is no tab.
    static let awayChanged = NSNotification.Name("dev.condu.mac.awayChanged")

    /// (Not private: the tests say it themselves.)
    func displays(asleep: Bool) {
        displaysSleep = asleep
        viewMayHaveChanged()
    }

    private func viewMayHaveChanged() {
        let now = (away: away, onView: onView), was = toldView
        if away { collapse() } else if menuBarDue, onView { lookAtMenuBar() }
        guard now != was, started else { return }
        toldView = now
        scheduleFollow()
        panels.values.forEach { $0.viewChanged() }
        if now.away != was.away { NotificationCenter.default.post(name: IslandController.awayChanged, object: nil, userInfo: ["away": now.away]) }
        if now.onView { canvas.needsDisplay = true }
        // What came while nobody was there is shown now.
        if !now.away { advancePopups() }
    }

    /// Looks off the main thread at what the menu bar shows; the island makes room once the answer is in.
    /// shortcut: looked at when the app in front or the screen changes, so what comes meanwhile is seen at the next change; only macOS 27 tells of the icons.
    private func lookAtMenuBar() {
        if let t = takenOverride {
            if t != taken {
                taken = t
                relayout(animated: true)
            }
            return
        }
        seesIcons = Screens.seesIcons
        guard let ns = nsScreen else { return }
        let frame = ns.frame, mainH = NSScreen.screens.first?.frame.height ?? frame.height, bar = screen.menuBarHeight
        let pid = NSWorkspace.shared.menuBarOwningApplication?.processIdentifier
        let work = services.work
        menuBarDue = false
        menuBarLooks += 1
        let look = menuBarLooks, watched = menuBarWatch?.drawer
        work.run {
            let seen = Screens.menuBarTaken(app: pid, frame: frame, mainHeight: mainH, bar: bar)
            let drawer = Trust.full ? Screens.menuBarDrawer : nil
            let watch = drawer == watched ? nil : drawer.flatMap { d in Screens.menuBarWatch(d).map { (d, $0) } }
            work.main { [weak self] in
                // An older look that came back late says nothing.
                guard let self = self, look == self.menuBarLooks else { return }
                if drawer != watched { self.watchMenuBar(watch) }
                guard seen != self.taken else { return }
                let clock = Placement.layout(self.screen, self.config.island, .idle).rect
                Log.debug("menu bar: \(seen.count) things, under the clock \(clock): \(seen.filter(clock.intersects))")
                self.taken = seen
                self.relayout(animated: true)
            }
        }
    }

    private func watchMenuBar(_ new: (drawer: pid_t, observer: AXObserver)?) {
        if let old = menuBarWatch { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(old.observer), .commonModes) }
        menuBarWatch = new
        if let new = new { CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(new.observer), .commonModes) }
    }

    /// Icons slide when one comes or goes, and macOS tells of every step: one look for those of a moment.
    @objc private func menuBarMoved() {
        guard !looksSoon else { return }
        looksSoon = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self else { return }
            self.looksSoon = false
            // An island that can't be seen makes no room: it looks once it is back.
            if self.onView { self.lookAtMenuBar() } else { self.menuBarDue = true }
        }
    }

    @objc private func appearanceChanged() {
        refreshTheme()
        canvas.needsDisplay = true
    }

    /// "Reduce motion" was switched on or off: the bars of a song stand still or move.
    @objc private func motionChanged() {
        canvas.needsDisplay = true
    }

    private func pickScreen() {
        let all = Screens.all()
        let pointer = Screens.underPointer().map(Screens.id)
        let chosen = Placement.pickScreen(all.map(\.1), mode: config.general.follow, fixed: config.general.fixedScreen,
                                          pointerOn: pointer)
        guard let info = chosen, let ns = all.first(where: { $0.1.id == info.id })?.0 else { return }
        let notchChanged = info.hasNotch != screen.hasNotch
        nsScreen = ns
        screen = info
        fullscreen = fullscreenOverride ?? Screens.isFullscreen(ns)
        if notchChanged { refreshTheme() }
    }

    /// With several screens and "follow", looks now and then which one the pointer is on.
    /// (Called at every look around: a screen may be plugged in or pulled out at any time.)
    private func scheduleFollow() {
        let wanted = config.general.follow == .follow && !away && !paused && NSScreen.screens.count > 1
        guard wanted != (followTimer != nil) else { return }
        followTimer?.invalidate()
        followTimer = !wanted ? nil : Timer.main(0.6, repeats: true, tolerance: 0.2) { [weak self] _ in
            guard let self = self, !self.isOpen, let under = Screens.underPointer(), Screens.id(under) != self.screen.id
            else { return }
            self.lookAround(animated: false)
        }
    }

    public func setWallpaperTheme(_ t: Theme?) {
        wallpaperTheme = t
        refreshTheme()
        canvas.needsDisplay = true
    }

    private func refreshTheme() {
        theme = config.resolvedTheme(wallpaper: wallpaperTheme,
                                     systemAccent: RGBA(NSColor.controlAccentColor))
        canvas.setColours(theme)
        blur.material = theme.isLight ? .popover : .hudWindow
        blur.appearance = NSAppearance(named: theme.isLight ? .aqua : .darkAqua)
        window.appearance = NSAppearance(named: theme.isLight ? .aqua : .darkAqua)
    }

    public var display: Int {
        guard let ns = nsScreen, let i = NSScreen.screens.firstIndex(of: ns) else { return 1 }
        return i + 1
    }

    private var idle: Idle { resting(config.island) }
    /// What the closed island shows with `island` when nothing is going on. (Settings' preview asks too.)
    func resting(_ island: IslandConfig) -> Idle { island.idle.resolved(seesIcons: seesIcons || !Placement.hangs(island)) }

    /// The tab whose doings the closed island shows. What the user started comes first; what is only coming (an event)
    /// shows where the island would show something anyway, not where the user wants a line or nothing.
    private var livePanel: Panel? {
        let live = config.panelOrder.compactMap { panels[$0] }.filter { $0.isLive }
        return live.first { $0.id != .calendar } ?? ([.line, .hidden].contains(idle) ? nil : live.first)
    }

    private var live: Bool { livePanel != nil }

    private var presence: Presence {
        PresenceRules.presence(fullscreen: fullscreen, paused: paused || aside, cfg: config.island)
    }

    private var locked: Bool { lockedOverride ?? Screens.locked }

    /// A popup can't be seen on the island now, or nobody is there to see it.
    private var busy: Bool { isOpen || presence == .hidden || locked }

    /// Nothing but an app in full screen hides the island: the level a volume key set still shows, and nothing else.
    private var onlyFullscreen: Bool { presence == .hidden && !paused && !aside && !locked }

    /// The size the island should have now.
    private func wantedSize() -> SizeClass {
        if isOpen { return .expanded }
        if let p = popups.current { return p.size }
        let rest: SizeClass
        // A timer needs no room for a title.
        let shown = livePanel
        if let shown = shown, shown.id != .music {
            rest = shown.id == .calendar && config.island.musicTitle ? .music : .collapsed
        } else {
            rest = PresenceRules.restSize(live: shown != nil, idle: idle, musicLine: config.island.musicLine,
                                          musicTitle: config.island.musicTitle)
        }
        return Placement.roomy(rest, screen, config.island, taken: taken, live: shown != nil)
    }

    private var unseen: Bool {
        PresenceRules.unseen(size, live: live, idle: config.island.idle)
    }

    // MARK: Layout and movement

    public func relayout(animated: Bool) {
        // Hidden, it doesn't stay open out of sight. (Closing it comes back here.)
        if isOpen, presence == .hidden { return collapse() }
        guard let ns = nsScreen else { return }
        guard presence == .normal || (onlyFullscreen && popups.current?.overFullscreen == true) else {
            ticker?.invalidate()
            ticker = nil
            placeBars(nil)
            window.orderOut(nil)
            place = .zero
            pointerMoved()
            return
        }
        let newSize = wantedSize()
        let newLayout = Placement.layout(screen, config.island, newSize)
        // (A layout counts from its screen's own corner: on another screen of the same size it is the same.)
        let moved = newLayout != layout || newSize != size || ns.frame != placedOn || !window.isVisible
        let came = ns.frame != placedOn
        size = newSize
        layout = newLayout
        placedOn = ns.frame
        guard moved else {
            canvas.needsDisplay = true
            return
        }
        canvas.resetPointer()

        let target = windowGoal, spot = pointerSpot, wasOn = NSMouseInRect(spot, place, false)
        place = Screens.appKit(target, on: ns)
        // Come from another screen, it is what the pointer waits for.
        if !isOpen, !came, !wasOn, NSMouseInRect(spot, place, false) { lay = spot }
        let goal = ShapeAnim.Shape(rect: layout.rect, radius: layout.radius, shoulder: layout.shoulder)
        if animated, window.isVisible {
            anim.go(to: goal)
            windowRect = windowRect.union(target).union(anim.current.rect)
        } else {
            anim.jump(to: goal)
            windowRect = target
        }
        window.setFrame(Screens.appKit(windowRect, on: ns), display: false)
        applyShape()
        if !window.isVisible { window.orderFrontRegardless() }
        canvas.needsDisplay = true
        if !anim.settled { startTicker() } else { settle() }
    }

    /// Where the window belongs while nothing moves. A thin line is hard to hit: its window is a little larger than that.
    private var windowGoal: Rect { size == .slim ? PresenceRules.catchZone(layout.rect) : layout.rect }

    private func startTicker() {
        guard ticker == nil else { return }
        lastFrame = ProcessInfo.processInfo.systemUptime
        ticker = Timer.main(1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
    }

    /// One frame of whatever moves. (Not private: the tests step it.)
    func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.05, now - lastFrame)
        lastFrame = now
        if !anim.settled {
            anim.step(dt)
            applyShape()
            if anim.settled { settle() }
        }
        frameDt = dt
        canvas.display()
        frameDt = 0
        // (At once: one more frame would draw the tab again as it stands.)
        if anim.settled, !contentMoving {
            ticker?.invalidate()
            ticker = nil
        }
    }

    /// Whether the tab asked for another frame at its last draw.
    private var contentMoving = false

    /// The movement is over: the window shrinks to the island.
    private func settle() {
        guard let ns = nsScreen else { return }
        windowRect = windowGoal
        window.setFrame(Screens.appKit(windowRect, on: ns), display: false)
        applyShape()
        canvas.needsDisplay = true
        // The window moved under a pointer that stood still: nobody said whether it is inside.
        pointerMoved()
    }

    /// Where the island belongs. (Not its window: that stays as large as the open island for a moment after it looks closed.)
    private var place = NSRect.zero
    /// Where the pointer lay when the closed island grew under it (a popup, the clock coming back): it rests on what is
    /// below. macOS says "entered" all the same.
    private var lay: NSPoint?
    /// A hand at rest moves the pointer by less than this.
    private static let atRest = 4.0
    /// Where the pointer is, for the tests.
    var pointerOverride: NSPoint?
    private var pointerSpot: NSPoint { pointerOverride ?? NSEvent.mouseLocation }

    /// The pointer came or moved, or the island did.
    func pointerMoved() {
        guard e2ePointer == nil else { return }
        let spot = pointerSpot, on = NSMouseInRect(spot, place, false)
        if on, !isOpen, let l = lay, hypot(spot.x - l.x, spot.y - l.y) < IslandController.atRest { return }
        lay = nil
        if on != pointerInside { pointer(inside: on) }
    }

    /// Puts the glass and the canvas where the shape is now.
    private func applyShape() {
        let cur = anim.current
        let local = cur.rect.offset(dx: -windowRect.x, dy: -windowRect.y)
        canvas.origin = CGPoint(x: layout.rect.x - windowRect.x, y: layout.rect.y - windowRect.y)
        let glass = theme.backdrop == .glass && !unseen
        blur.isHidden = !glass
        guard glass, let root = window.contentView else { return }
        // The glass is the body without the shoulders; AppKit counts from the bottom here.
        let body = Rect(x: local.x + cur.shoulder, y: local.y, w: local.w - 2 * cur.shoulder, h: local.h)
        blur.frame = NSRect(x: body.x, y: Double(root.bounds.height) - body.y - body.h, width: body.w, height: body.h)
        blur.layer?.cornerRadius = CGFloat(cur.radius)
        blur.layer?.maskedCorners = layout.hanging
            ? [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
    }

    // MARK: Drawing

    func draw(_ ctx: CGContext, canvas: IslandCanvas) {
        guard !unseen else {
            canvas.hits = HitMap()
            canvas.setFields([])
            placeBars(nil)
            contentMoving = false
            pictured = nil
            placePicture(nil, cut: nil, alpha: 0)
            return
        }
        let cur = anim.current
        let local = cur.rect.offset(dx: -windowRect.x, dy: -windowRect.y)
        let shape = IslandShape.path(local, radius: cur.radius, shoulder: cur.shoulder, hanging: layout.hanging)
        // Nothing is under it yet: written, not blended. In see-through colours that saves two fifths of a draw.
        ctx.setBlendMode(.copy)
        ctx.addPath(shape)
        ctx.setFillColor(theme.tint.cg)
        ctx.fillPath()
        ctx.setBlendMode(.normal)

        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        ctx.translateBy(x: canvas.origin.x, y: canvas.origin.y)
        // What is in it comes in as the island reaches its size.
        let goal = layout.rect
        let progress = anim.settled ? 1 : clamp(1 - abs(goal.h - cur.rect.h) / max(1, abs(goal.h - anim.from.rect.h)), 0, 1)
        let alpha = size == .expanded || size == .popup ? progress * progress : 1
        ctx.setAlpha(CGFloat(alpha))

        // While the island moves it is drawn 60 times a second anyway, and cut to its shape; then the layers go on.
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        func paint(_ p: Painter) {
            p.hovered = canvas.hovered
            p.pressed = canvas.pressedAction
            p.rested = canvas.rested
            p.dt = frameDt
            p.beat = still ? nil : CACurrentMediaTime()
            p.barsMoveAlone = anim.settled && !still
            drawContent(p)
        }
        let how = MovingContent.rule(opening: size == .expanded && !anim.settled, tabMoves: contentMoving, have: pictured != nil && !canvas.asked, frame: frameDt > 0,
                                     samePointer: pictured.map { $0.hovered == canvas.hovered && $0.pressed == canvas.pressedAction } ?? false)
        if how == .pictured {
            let made = Painter.picture(width: goal.w, height: goal.h, scale: Double(window.backingScaleFactor), theme: theme, live: true, paint)
            pictured = made.image.flatMap { image in made.painter.map { (image, $0, canvas.hovered, canvas.pressedAction) } }
        } else if how == .kept {
            keptFrames += 1
        } else {
            pictured = nil
        }
        let p: Painter
        if let have = pictured {
            p = have.painter
        } else {
            p = Painter(ctx: ctx, theme: theme, live: true)
            paint(p)
        }
        placePicture(pictured?.image, cut: shape, alpha: alpha)
        ctx.restoreGState()
        // On the edge of the shape as it is now, also while that moves.
        if let edge = p.edge {
            ctx.saveGState()
            ctx.addPath(shape)
            ctx.clip()
            ctx.setAlpha(CGFloat(alpha))
            IslandEdge.draw(ctx, edge, theme: theme, local, radius: cur.radius, shoulder: cur.shoulder, hanging: layout.hanging)
            ctx.restoreGState()
        }
        // (An island that was put away may still be asked to draw; nothing moves in it.)
        placeBars(window.isVisible ? p.rhythm : nil)

        canvas.hits = p.hits
        canvas.named = p.saying != nil
        var fields = p.fields
        if let f = focusNext, let i = fields.firstIndex(where: { $0.id == f }) {
            fields[i].focus = true
            focusNext = nil
        }
        canvas.setFields(isOpen ? fields : [])
        contentMoving = p.wantsFrame
        if p.wantsFrame { startTicker() }
    }

    /// Shows the tab's picture where the tab belongs, cut to `cut` (the island's shape now, in the window from its
    /// top left) and at `alpha`; nil takes it away.
    private func placePicture(_ image: CGImage?, cut: CGPath?, alpha: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let image = image, let cut = cut, let root = window.contentView else {
            picture.isHidden = true
            picture.contents = nil
            return
        }
        let o = canvas.origin, w = layout.rect.w, h = layout.rect.h
        // (Layers count from the bottom, the island from the top.)
        picture.frame = CGRect(x: Double(o.x), y: Double(root.bounds.height) - Double(o.y) - h, width: w, height: h)
        picture.contentsScale = window.backingScaleFactor
        picture.contents = image
        picture.opacity = Float(alpha)
        var turned = CGAffineTransform(translationX: -o.x, y: CGFloat(h) + o.y).scaledBy(x: 1, y: -1)
        pictureShape.path = cut.copy(using: &turned)
        picture.isHidden = false
    }

    private func placeBars(_ wanted: RhythmRequest?) {
        bars.show(wanted, origin: canvas.origin, height: window.contentView?.bounds.height ?? 0)
    }

    /// Everything in the island, in its own coordinates. Also used for pictures.
    func drawContent(_ p: Painter) {
        switch size {
        case .expanded: drawOpen(p)
        case .level, .popup: if let popup = popups.current { PopupDrawing.draw(p, popup, layout, notch: hasNotchLayout) }
        case .slim: break
        case .edge, .idle, .collapsed, .music: drawClosed(p)
        }
    }

    private var hasNotchLayout: Bool { screen.hasNotch && layout.hanging }

    private func drawOpen(_ p: Painter) {
        if let panel = front {
            OpenIsland.draw(p, layout, panel, config.panelOrder, active: page == nil ? active : nil,
                            badges: Dictionary(uniqueKeysWithValues: config.panelOrder.map { ($0, panels[$0]?.badge ?? 0) }),
                            keys: [.search: Hotkeys.shown(config.search.hotkey)])
        }
    }

    private func drawClosed(_ p: Painter) {
        p.hit(Rect(x: 0, y: 0, w: layout.rect.w, h: layout.rect.h), Action("island.open"), hover: false)
        if livePanel?.drawClosed(p, layout) == true { return }
        guard size == .idle else { return }
        PopupDrawing.clock(p, layout, notch: hasNotchLayout, unread: panels.values.reduce(0) { $0 + $1.badge })
    }

    /// The closed island shows the time: draw it again when the minute turns.
    private func scheduleClock() {
        clockTimer?.invalidate()
        let now = Now.date
        let next = 60 - now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60) + 0.05
        clockTimer = Timer.main(next, repeats: false, tolerance: 0.5) { [weak self] _ in
            guard let self = self else { return }
            if !self.isOpen, self.size == .idle, self.window.isVisible { self.canvas.needsDisplay = true }
            // Should nobody have said that the Mac was unlocked, what waits for it begins now.
            self.advancePopups()
            self.scheduleClock()
        }
    }

    // MARK: Opening and closing

    public func expand(_ tab: PanelID? = nil, keyboard: Bool = false) { expand(tab, keyboard: keyboard, page: nil) }

    private func expand(_ tab: PanelID?, keyboard: Bool, page own: Panel?) {
        if let own = own ?? (tab == nil && !isOpen ? first : nil), isOpen || presence == .normal {
            bring(active, page: own)
        } else if let tab = tab, config.panelOrder.contains(tab), tab != active || page != nil { bring(tab) }
        closeTimer?.invalidate()
        guard !isOpen else {
            canvas.needsDisplay = true
            return
        }
        guard presence == .normal else { return }
        isOpen = true
        popups.tick(nowMs: Now.uptimeMs, durationMs: config.popups.durationMs, busy: true)
        popupTimer?.invalidate()
        front?.opened()
        relayout(animated: true)
        if keyboard { window.makeKey() }
        // A click anywhere else closes it: in another app, and in a window of Condu's own (Settings), which macOS tells apart.
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        outsideClicks = [NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            if event.window !== self?.window { self?.clickedOutside() }
            return event
        }].compactMap { $0 }
        if e2ePointer == nil, let others = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in self?.clickedOutside() }) {
            outsideClicks.append(others)
        }
    }

    private func clickedOutside() {
        guard isOpen, !draggingIn, emoji(evenWithKeyboard: true)?.contains(NSEvent.mouseLocation) != true else { return }
        collapse()
    }

    public func collapse() {
        closeTimer?.invalidate()
        openTimer?.invalidate()
        guard isOpen else { return }
        isOpen = false
        draggingIn = false
        pickingEmoji = false
        front?.closed()
        page = nil
        canvas.removeFields()
        focusNext = nil
        if window.isKeyWindow { window.resignKey() }
        outsideClicks.forEach(NSEvent.removeMonitor)
        outsideClicks = []
        // A pointer still on it must leave before it opens again.
        if pointerInside { dwell.blockUntilLeave() }
        relayout(animated: true)
        advancePopups()
    }

    public func toggle(_ tab: PanelID) {
        if isOpen, active == tab, page == nil {
            collapse()
        } else {
            expand(tab, keyboard: true)
            if let field = front?.keyboardField { focus(field) }
        }
    }

    @objc private func resignedKey() {
        // The keyboard went to another app: whatever held the island open is over.
        guard isOpen, !pointerInside, !draggingIn, e2ePointer == nil else { return }
        scheduleClose()
    }

    /// Where an emoji is being picked for one of our fields.
    /// (Going through all windows takes a millisecond: not twice a second while the island has the keyboard, which holds it open anyway.)
    private func emoji(evenWithKeyboard: Bool = false) -> NSRect? {
        canvas.hasField ? emojiOverride ?? (window.isKeyWindow && !evenWithKeyboard ? nil : Screens.emojiWindow()) : nil
    }

    private var holdsOpen: Bool {
        let picking = emoji() != nil
        // It is picked: the field goes on.
        if pickingEmoji, !picking, canvas.hasField { window.makeKey() }
        pickingEmoji = picking
        // (Something is held while the pointer slips off the island: its edge is easily left.)
        return picking || canvas.pressedAction != nil || canvas.hasKeyboard || draggingIn || (front?.holdsOpen ?? false)
    }

    private func scheduleClose(atLeast least: Double = 0) {
        closeTimer?.invalidate()
        closeTimer = Timer.scheduledTimer(withTimeInterval: max(least, Double(config.island.collapseDelayMs) / 1000), repeats: false) { [weak self] _ in
            guard let self = self, self.isOpen, !self.pointerInside else { return }
            if self.holdsOpen {
                // Look again later: the field may have given the keyboard back. Not at once, even with no delay set.
                self.scheduleClose(atLeast: 0.5)
                return
            }
            self.collapse()
        }
    }

    public func setPaused(_ p: Bool) {
        guard paused != p else { return }
        paused = p
        // (Back, it may belong on another screen: the pointer wasn't followed.)
        if p { presenceChanged() } else { lookAround(animated: false) }
    }

    public func hide(_ on: Bool) {
        guard aside != on else { return }
        aside = on
        presenceChanged()
    }

    private func presenceChanged() {
        relayout(animated: false)
        advancePopups()
        viewMayHaveChanged()
    }

    // MARK: CanvasOwner

    /// Tests say where the pointer is instead of moving it.
    var e2ePointer: Bool?

    /// The tests' island heeds only the tests: whoever works at the Mac
    /// meanwhile clicks through it, and neither opens nor closes it, nor
    /// hides it with an app in full screen, nor makes it room with its menus. (Said before it starts.)
    func heedOnlyTests() {
        e2ePointer = false
        lockedOverride = false
        fullscreenOverride = false
        takenOverride = []
        window.ignoresMouseEvents = true
    }

    func pointerLeft() {
        if e2ePointer == nil { pointer(inside: false) }
    }

    func pointer(inside: Bool) {
        pointerInside = inside
        openTimer?.invalidate()
        if inside {
            closeTimer?.invalidate()
            guard !isOpen else { return }
            let delay = config.island.hoverDelayMs
            if dwell.update(inside: true, nowMs: Now.uptimeMs, delayMs: delay) {
                rested()
                return
            }
            openTimer = Timer.scheduledTimer(withTimeInterval: Double(delay) / 1000 + 0.01, repeats: false) { [weak self] _ in
                guard let self = self, self.pointerInside, !self.isOpen else { return }
                if self.dwell.update(inside: true, nowMs: Now.uptimeMs, delayMs: delay) { self.rested() }
            }
        } else {
            _ = dwell.update(inside: false, nowMs: Now.uptimeMs, delayMs: 0)
            if isOpen { scheduleClose() } else if waitsForClick { advancePopups() }
        }
    }

    /// What shows leads out of the island, to Settings: only a click on it does that, and it stays while the pointer is on it.
    private var waitsForClick: Bool { popups.current?.action?.id == "settings" }

    /// The pointer has been on the closed island for long enough: it opens, on the tab a popup is about.
    private func rested() {
        guard !waitsForClick else { return }
        // One that leads to a page of Condu's own has done its work: it doesn't come back.
        if let a = popups.current?.action, IslandController.ownPages.contains(a.id) {
            popups.dismiss()
            popupTimer?.invalidate()
            return perform(a)
        }
        expand(popups.current?.action.flatMap { $0.id == "tab" ? PanelID(rawValue: $0.arg) : nil })
    }

    func pressed(_ press: Press) {
        let a = press.action
        switch a.id {
        case "island.open":
            if press.phase == .up { expand() }
        case "tab":
            guard press.phase == .up, let id = PanelID(rawValue: a.arg) else { break }
            // Whoever goes on to a tab has seen the page of the first start.
            if let f = first, page === f { answered() }
            switchTo(id)
        case "popup":
            guard press.phase == .up else { return }
            let action = popups.current?.action
            popups.dismiss()
            popupTimer?.invalidate()
            if let action = action, action.id != "settings" { perform(action) } else {
                if let page = action?.arg { openSettings?(page) }
                relayout(animated: true)
                advancePopups()
            }
        default:
            front?.press(press)
        }
        canvas.needsDisplay = true
    }

    /// What popups lead to that is no tab: the page of the first start (it waits in `first`), and the one about a newer Condu.
    private static let ownPages: Set = ["first", "update"]

    /// Something a popup was about, clicked: "tab:calendar" opens that tab.
    private func perform(_ action: Action) {
        if action.id == "tab", let id = PanelID(rawValue: action.arg) { expand(id) } else if IslandController.ownPages.contains(action.id) {
            expand(nil, keyboard: false, page: action.id == "update" ? updatePage?() : nil)
        } else {
            expand()
            front?.act(action)
        }
    }

    func clickedNothing() {
        if !isOpen, presence == .normal { expand() } else if isOpen, canvas.hasKeyboard { window.makeFirstResponder(canvas) }
    }

    func scrolled(dy: Double, x: Double, y: Double) {
        guard isOpen else { return }
        if y < layout.tabGround.y {
            // Over the tab row the wheel goes through the tabs.
            let order = config.panelOrder
            guard abs(dy) > 2, page == nil, let i = order.firstIndex(of: active) else { return }
            tabScroll += dy
            if abs(tabScroll) > 30 {
                let next = clamp(i + (tabScroll < 0 ? 1 : -1), 0, order.count - 1)
                tabScroll = 0
                if order[next] != active { switchTo(order[next]) }
            }
            return
        }
        front?.scrolled(dy: dy, x: x, y: y)
    }

    func key(_ key: Key) -> Bool {
        guard isOpen else { return false }
        if front?.key(key) == true {
            canvas.needsDisplay = true
            return true
        }
        if key == .escape {
            collapse()
            return true
        }
        return false
    }

    func fieldChanged(_ id: String, _ text: String) {
        front?.fieldChanged(id, text)
        canvas.needsDisplay = true
    }

    func fieldCommitted(_ id: String, _ text: String) {
        front?.fieldCommitted(id, text)
        canvas.needsDisplay = true
    }

    func dragEntered(_ urls: [URL]) -> Bool {
        // Files held over the island open the tab in front if it takes them, else the File shelf.
        // The island is usually closed by then: the pointer went to Finder for them.
        let taker = [active, .shelf].first { panels[$0]?.accepts(urls) == true }
        guard let tab = taker else { return false }
        draggingIn = true
        panels[tab]?.filesHeld = true
        expand(tab)
        canvas.needsDisplay = true
        return true
    }

    func dragExited() {
        draggingIn = false
        canvas.needsDisplay = true
        // While something is dragged nobody says that the pointer left. (After Esc it is still here.)
        pointer(inside: e2ePointer ?? NSMouseInRect(pointerSpot, place, false))
    }

    func dropped(_ urls: [URL]) {
        draggingIn = false
        front?.dropped(urls)
        canvas.needsDisplay = true
    }

    func dragItems(_ action: Action) -> [NSPasteboardWriting] {
        front?.dragItems(action) ?? []
    }

    func dragOperations(_ action: Action) -> NSDragOperation {
        front?.dragOperations(action) ?? .copy
    }

    func dragEnded(_ action: Action, operation: NSDragOperation) {
        front?.dragEnded(action, operation: operation)
        canvas.needsDisplay = true
    }

    // MARK: PanelHost

    public func redraw() {
        if Thread.isMainThread { askForDraw() } else {
            DispatchQueue.main.async { [weak self] in self?.askForDraw() }
        }
    }

    /// While frames are drawn anyway, what is asked for rides on the next one. A draw of its own doubled the work
    /// of a scroll: every turn of the wheel drew the tab once more, where the list had not even moved (docs/footprint.md).
    private func askForDraw() {
        if ticker != nil { canvas.asked = true } else { canvas.needsDisplay = true }
    }

    /// Posted (on the main thread) when the island was asked to say something
    /// of Condu's own that must be seen (a reminder, a timer that ended):
    /// the Notifications tab keeps those. `userInfo`: "title", "body", "counted" (`Popup.counted`).
    public static let said = NSNotification.Name("dev.condu.mac.said")

    public func show(_ popup: Popup) {
        let work = { [weak self] in
            guard let self = self else { return }
            // (What Condu says of itself and leads to no tab is no news of the day: it goes when nobody clicks it.)
            if case .message = popup.kind, popup.canWait, !IslandController.ownPages.union(["settings"]).contains(popup.action?.id ?? "") {
                NotificationCenter.default.post(name: IslandController.said, object: nil, userInfo: ["title": popup.title, "body": popup.body, "counted": popup.counted])
            }
            if self.popups.push(popup, nowMs: Now.uptimeMs, busy: self.busy, onlyFullscreen: self.onlyFullscreen) {
                self.ring()
                self.relayout(animated: true)
                self.schedulePopup()
            }
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    private func schedulePopup() {
        popupTimer?.invalidate()
        guard let left = popups.msLeft(nowMs: Now.uptimeMs, durationMs: config.popups.durationMs) else { return }
        popupTimer = Timer.scheduledTimer(withTimeInterval: Double(left) / 1000 + 0.02, repeats: false) { [weak self] _ in
            self?.advancePopups()
        }
    }

    /// The Mac slept, or its clock was set (or moved by a test): whatever waits for a time looks again.
    func timeJumped() {
        advancePopups()
        scheduleClock()
        panels.values.forEach { $0.viewChanged() }
        canvas.needsDisplay = true
    }

    /// Lets a popup end, or one that waited begin.
    private func advancePopups() {
        if waitsForClick, pointerInside, !busy, !away { return }
        // (On displays that sleep a popup would come and go unseen. `show` still begins one at once: its sound is heard.)
        if popups.tick(nowMs: Now.uptimeMs, durationMs: config.popups.durationMs, busy: busy || away, onlyFullscreen: onlyFullscreen) {
            ring()
            relayout(animated: true)
        }
        schedulePopup()
    }

    /// The sound of a popup that has just come into view; once for several that follow each other.
    private func ring() {
        guard popups.current?.sound == true, rangAt.map({ Now.uptimeMs - min($0, Now.uptimeMs) > 45_000 }) ?? true else { return }
        rangAt = Now.uptimeMs
        services.chime.play("Ping")
    }

    public func open(_ url: URL) {
        if let hook = openHook {
            hook(url.absoluteString)
            return
        }
        guard IslandController.isApp(url) else {
            NSWorkspace.shared.open(url)
            return
        }
        // An app is opened as an app. Opened like any file, macOS wants to hand on the right to write into
        // it, refuses that, and tells the user Condu "was prevented from modifying apps".
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let e = error { Log.debug("an app couldn't be opened: \((e as NSError).code)") }
        }
    }

    static func isApp(_ url: URL) -> Bool { url.isFileURL && url.pathExtension.lowercased() == "app" }

    public func reveal(_ url: URL) {
        if let hook = openHook {
            hook("reveal " + url.path)
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func setConfig(table: String, key: String, value: String) {
        guard !store.set(table: table, key: key, value: value), store.stuck || store.shut else { return }
        // Not without a word: the button pressed in the tab did nothing.
        show(Popup(kind: .message, symbols: ["exclamationmark.triangle"], title: tr("Nothing was changed"),
                   body: store.stuck ? tr("config.toml can't be read as it is. Settings says why.") : tr("config.toml can't be written to"),
                   canWait: true, key: "config"))
    }

    public func switchTo(_ panel: PanelID) {
        guard config.panelOrder.contains(panel) else { return }
        if !isOpen {
            expand(panel)
            return
        }
        guard panel != active || page != nil else { return }
        bring(panel)
        // The tab was clicked: its field may take the keyboard.
        if let field = front?.keyboardField { focus(field) }
        canvas.needsDisplay = true
    }

    public func focus(_ field: String) {
        // (A key of every app may ask while the island is hidden and doesn't open: its field would take the keyboard later.)
        guard isOpen else { return }
        focusNext = field
        window.makeKey()
        canvas.needsDisplay = true
    }

    public func liveChanged() {
        let work = { [weak self] in
            guard let self = self else { return }
            if !self.isOpen { self.relayout(animated: true) }
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    // MARK: For the tests

    /// A picture of what is in the island now, without its window.
    func snapshot() -> CGImage? {
        Painter.picture(width: layout.rect.w, height: layout.rect.h, theme: theme) { p in
            let shape = IslandShape.path(Rect(x: 0, y: 0, w: self.layout.rect.w, h: self.layout.rect.h),
                                         radius: self.layout.radius, shoulder: self.layout.shoulder, hanging: self.layout.hanging)
            p.ctx.addPath(shape)
            p.ctx.setFillColor(self.theme.tint.alpha(self.theme.backdrop == .glass ? 1.6 : 1).cg)
            p.ctx.fillPath()
            p.ctx.addPath(shape)
            p.ctx.clip()
            self.drawContent(p)
            if let edge = p.edge {
                IslandEdge.draw(p.ctx, edge, theme: self.theme, Rect(x: 0, y: 0, w: self.layout.rect.w, h: self.layout.rect.h),
                                radius: self.layout.radius, shoulder: self.layout.shoulder, hanging: self.layout.hanging)
            }
        }.image
    }

    var animating: Bool { !anim.settled }
    /// (A tab is told that it opened before the island sets out: open and not yet at the open size is on its way too.)
    public var moving: Bool { animating || (isOpen && size != .expanded) }
    /// Whether it is being drawn 60 times a second.
    var ticking: Bool { ticker != nil }
    var popup: Popup? { popups.current }
    func finishAnimation() {
        guard !anim.settled else { return }
        anim.jump(to: anim.goal)
        settle()
        canvas.display()
    }
}

/// What the island remembers between starts.
struct IslandState: Codable {
    var tab = ""
    /// The Condu that ran last; none before 0.3.0.
    var version: String?
    /// The page of the first start still waits for its answer.
    var choosing: Bool?
    /// The newer Condu the user was told of last.
    var told: String?
}
