import Foundation
import Testing
@testable import ConduCore

/// Screens as the Macs with Apple silicon have them, in points at the default
/// scaling. The first one was measured on a real MacBook Air M2; the others'
/// notch sizes are taken from that and are not measured: the code never
/// relies on them, it asks the screen.
enum Screens {
    static let airM2 = ScreenInfo(id: "air-m2", width: 1470, height: 956, notchX: 645.5, notchWidth: 179,
                                  notchHeight: 32, menuBarHeight: 33)
    static let air15 = ScreenInfo(id: "air-15", width: 1710, height: 1112, notchX: 765.5, notchWidth: 179,
                                  notchHeight: 32, menuBarHeight: 33)
    static let pro14 = ScreenInfo(id: "pro-14", width: 1512, height: 982, notchX: 663.5, notchWidth: 185,
                                  notchHeight: 32, menuBarHeight: 33)
    static let pro16 = ScreenInfo(id: "pro-16", width: 1728, height: 1117, notchX: 771.5, notchWidth: 185,
                                  notchHeight: 32, menuBarHeight: 33)
    /// MacBook Air and Pro 13" with M1 or M2: no notch.
    static let airM1 = ScreenInfo(id: "air-m1", width: 1440, height: 900, menuBarHeight: 24)
    static let imac24 = ScreenInfo(id: "imac-24", width: 2240, height: 1260, menuBarHeight: 24)
    static let studioDisplay = ScreenInfo(id: "studio", width: 2560, height: 1440, menuBarHeight: 24)
    static let fullHD = ScreenInfo(id: "hd", width: 1920, height: 1080, menuBarHeight: 24, scale: 1, isPrimary: false)
    static let ultrawide = ScreenInfo(id: "wide", width: 3440, height: 1440, menuBarHeight: 24, scale: 1, isPrimary: false)
    /// The smallest scaling a 13" panel offers.
    static let small = ScreenInfo(id: "small", width: 1024, height: 640, menuBarHeight: 24)

    static let withNotch = [airM2, air15, pro14, pro16]
    static let withoutNotch = [airM1, imac24, studioDisplay, fullHD, ultrawide, small]
    static let all = withNotch + withoutNotch
}

@Suite struct PlacementTests {
    let cfg = IslandConfig()

    @Test func onANotchTheClosedIslandIsTheNotchMadeWider() {
        for screen in Screens.withNotch {
            for size in [SizeClass.idle, .collapsed, .music, .level] {
                let l = Placement.layout(screen, cfg, size)
                #expect(l.rect.y == 0, "\(screen.id) \(size): flush with the top edge")
                let edge = size == .collapsed || size == .music ? Placement.edgeH : 0
                #expect(l.rect.h == screen.notchHeight + edge, "\(screen.id) \(size): as tall as the notch, and its edge below that")
                #expect(l.leftEar.h == screen.notchHeight && l.rightEar.h == screen.notchHeight)
                #expect(abs(l.rect.midX - screen.centreX) <= 0.5, "\(screen.id) \(size): centred on the notch")
                #expect(l.rect.w > screen.notchWidth)
                #expect(l.topInset == 0)
            }
        }
    }

    @Test func nothingIsEverDrawnUnderTheNotch() {
        for screen in Screens.withNotch {
            let notch = Rect(x: screen.notchX, y: 0, w: screen.notchWidth, h: screen.notchHeight)
            for size in SizeClass.allCases {
                let l = Placement.layout(screen, cfg, size)
                for ear in [l.leftEar, l.rightEar] where !ear.isEmpty {
                    let onScreen = ear.offset(dx: l.rect.x, dy: l.rect.y)
                    #expect(!onScreen.inset(0.01).intersects(notch), "\(screen.id) \(size): an ear is under the notch")
                    #expect(ear.w >= 24 || size == .slim || size == .edge, "\(screen.id) \(size): an ear has room for a picture")
                }
                if !size.isClosed, size != .level {
                    #expect(l.content.y == screen.notchHeight, "\(screen.id) \(size): the content starts below the notch")
                }
            }
        }
    }

    @Test func theMeasuredMacBookAirM2IsPlacedExactly() {
        let l = Placement.layout(Screens.airM2, cfg, .collapsed)
        // 179 (notch) + 2 × 40 (ears) + 2 × 12 (shoulders), centred on x = 735.
        #expect(l.rect == Rect(x: 594, y: 0, w: 283, h: 35))
        #expect(l.leftEar == Rect(x: 12, y: 0, w: 39.5, h: 32))
        #expect(l.rightEar == Rect(x: 230.5, y: 0, w: 40.5, h: 32))
        let open = Placement.layout(Screens.airM2, cfg, .expanded)
        #expect(open.rect == Rect(x: 405, y: 0, w: 660, h: 258))
        #expect(open.content == Rect(x: 12, y: 32, w: 636, h: 226))
    }

    @Test func withoutANotchItIsAPillInTheMiddleAsTallAsTheMenuBar() {
        for screen in Screens.withoutNotch {
            let l = Placement.layout(screen, cfg, .collapsed)
            #expect(l.rect.y == 0)
            #expect(l.rect.h == screen.menuBarHeight)
            #expect(abs(l.rect.midX - screen.width / 2) <= 0.5)
            #expect(l.rect.w == 200)
            #expect(l.topInset == 0)
            #expect(Placement.layout(screen, cfg, .expanded).content.y == 0)
        }
    }

    @Test func theSlimLineOnANotchIsTheNotchItself() {
        let l = Placement.layout(Screens.pro14, cfg, .slim)
        #expect(l.rect == Rect(x: 664, y: 0, w: 185, h: 32))
        #expect(l.shoulder == 0)
        let plain = Placement.layout(Screens.airM1, cfg, .slim)
        #expect((plain.rect.w, plain.rect.h, plain.rect.y) == (120, 6, 0))
    }

    @Test func theThinLineIsNeverThinnerThanTwoOrThickerThanTwelve() {
        var c = IslandConfig()
        c.slimH = 0.5
        #expect(Placement.size(Screens.airM1, c, .slim).h == 2)
        c.slimH = 40
        #expect(Placement.size(Screens.airM1, c, .slim).h == 12)
    }

    @Test func theIslandIsOnItsScreenAtEverySizeOnEveryMac() {
        for shape in [Shape.auto, .hanging, .floating] {
            var c = IslandConfig()
            c.shape = shape
            for screen in Screens.all {
                let whole = Rect(x: 0, y: 0, w: screen.width, h: screen.height)
                for size in SizeClass.allCases {
                    let l = Placement.layout(screen, c, size)
                    #expect(whole.holds(l.rect), "\(shape) \(screen.id) \(size): \(l.rect)")
                    #expect(l.rect.w > 0 && l.rect.h > 0)
                    #expect(l.radius <= l.rect.h / 2 + 0.01)
                    #expect(Rect(x: 0, y: 0, w: l.rect.w, h: l.rect.h).holds(l.content))
                }
            }
        }
    }

    @Test func aFloatingIslandFarFromTheTopAndTallEndsOnTheScreen() {
        var c = IslandConfig()
        c.shape = .floating
        c.topOffset = 200
        c.expandedH = 600
        let l = Placement.layout(ScreenInfo(id: "small", width: 1280, height: 800), c, .expanded)
        #expect(l.rect.y == 224 && l.rect.maxY == 800 - 8, "\(l.rect)")
        #expect(Placement.layout(ScreenInfo(id: "large", width: 1920, height: 1080), c, .expanded).rect.h == 600)
    }

    @Test func theOpenIslandIsNeverNarrowerThanItsTabsNeed() {
        var c = IslandConfig()
        c.expandedW = 520
        for screen in Screens.all {
            #expect(Placement.layout(screen, c, .expanded).rect.w >= 520, "\(screen.id)")
            #expect(Placement.layout(screen, c, .expanded).content.w >= 496, "\(screen.id)")
        }
    }

    @Test func aFloatingIslandSitsBelowTheMenuBarAndHasNoShoulders() {
        var c = IslandConfig()
        c.shape = .floating
        let l = Placement.layout(Screens.airM1, c, .collapsed)
        #expect(l.rect.y == 24 + 8)
        #expect(l.shoulder == 0)
        #expect(!l.hanging)
        #expect(l.rect.h == 34)
        let onNotch = Placement.layout(Screens.airM2, c, .expanded)
        #expect(onNotch.rect.y == 33 + 8)
        #expect(onNotch.topInset == 0, "below the notch nothing has to be kept free")
    }

    @Test func aHiddenMenuBarStillGivesAUsableHeight() {
        var screen = Screens.airM1
        screen.menuBarHeight = 0
        #expect(Placement.closedHeight(screen, cfg) == 30)
    }

    @Test func aNotchOffCentreNeverPushesTheIslandOffTheScreen() {
        let odd = ScreenInfo(id: "odd", width: 800, height: 600, notchX: 20, notchWidth: 100, notchHeight: 30)
        let l = Placement.layout(odd, cfg, .expanded)
        #expect(l.rect.x == 0)
        #expect(l.rect.maxX <= 800)
    }

    @Test func theClosedIslandStepsBackToTheNotchToLeaveTheMenuBarFree() {
        let s = Screens.airM2
        let idle = Placement.layout(s, cfg, .idle).rect, music = Placement.layout(s, cfg, .music).rect
        let pill = Placement.layout(s, cfg, .collapsed).rect
        let shoulder = Placement.shoulder
        // The front app's last menu, reaching under the left ear; the Apple menu, far from it.
        let menu = Rect(x: idle.x - 20, y: 0, w: 40, h: 33), apple = Rect(x: 10, y: 0, w: 30, h: 33)
        #expect(Placement.roomy(.idle, s, cfg, taken: [apple]) == .idle)
        #expect(Placement.roomy(.idle, s, cfg, taken: [apple, menu]) == .slim)
        // VS Code's last menu, measured: the room around its name reaches under the shoulder only. A point more is too much.
        #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: 534, y: 0, w: 48, h: 33)]) == .idle)
        #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: idle.x + shoulder - 48 + 1, y: 0, w: 48, h: 33)]) == .slim)
        // Likewise an icon at the right.
        #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: idle.maxX - shoulder, y: 0, w: 38, h: 33)]) == .idle)
        #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: idle.maxX - shoulder - 1, y: 0, w: 38, h: 33)]) == .slim)
        // macOS 27 says only from where on the bar is in use. Measured: the usual icons with macOS' indicator, then four more.
        #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: 974.5, y: 0, w: 475.5, h: 33)]) == .idle)
        #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: 850.5, y: 0, w: 599.5, h: 33)]) == .slim)
        // Music gives up its title first, then its cover.
        #expect(Placement.roomy(.music, s, cfg, taken: [Rect(x: music.x, y: 0, w: pill.x - music.x, h: 33)]) == .collapsed)
        #expect(Placement.roomy(.music, s, cfg, taken: [Rect(x: pill.x + shoulder, y: 0, w: 10, h: 33)]) == .slim)
        // While something goes on its edge stays, below the notch and no wider than it; where there is none, the thin line.
        let full = [Rect(x: 0, y: 0, w: 1470, h: 33)]
        #expect(Placement.roomy(.music, s, cfg, taken: full, live: true) == .edge && Placement.roomy(.idle, s, cfg, taken: full) == .slim)
        #expect(Placement.roomy(.collapsed, Screens.airM1, cfg, taken: full, live: true) == .slim)
        let edge = Placement.layout(s, cfg, .edge)
        #expect(edge.body.w == s.notchWidth && abs(edge.rect.x + edge.body.x - s.notchX) <= 0.5 && edge.rect.h > s.notchHeight && edge.onlyEdge)
        // What lasts a moment, and the open island, cover the menus while they are there.
        for size in [SizeClass.level, .popup, .expanded, .slim] {
            #expect(Placement.roomy(size, s, cfg, taken: [menu]) == size)
        }
    }

    @Test func withoutANotchThePillStepsBackToTheThinLineAndAFloatingIslandNeverHasTo() {
        for s in Screens.withoutNotch {
            let pill = Placement.layout(s, cfg, .idle).rect
            #expect(Placement.roomy(.idle, s, cfg, taken: [Rect(x: pill.maxX - 20, y: 0, w: 30, h: s.menuBarHeight)]) == .slim, "\(s.id)")
        }
        var floating = cfg
        floating.shape = .floating
        for s in Screens.all {
            let bar = Rect(x: 0, y: 0, w: s.width, h: max(s.menuBarHeight, s.notchHeight))
            #expect(Placement.roomy(.idle, s, floating, taken: [bar]) == .idle, "\(s.id): below the menu bar")
        }
    }

    @Test func theScreenIsPickedAsTheSettingSays() {
        let screens = [Screens.airM2, Screens.fullHD]
        #expect(Placement.pickScreen(screens, mode: .primary, fixed: nil, pointerOn: "hd")?.id == "air-m2")
        #expect(Placement.pickScreen(screens, mode: .follow, fixed: nil, pointerOn: "hd")?.id == "hd")
        #expect(Placement.pickScreen(screens, mode: .follow, fixed: nil, pointerOn: nil)?.id == "air-m2")
        #expect(Placement.pickScreen(screens, mode: .fixed, fixed: "hd", pointerOn: "air-m2")?.id == "hd")
        #expect(Placement.pickScreen(screens, mode: .fixed, fixed: "gone", pointerOn: nil)?.id == "air-m2")
        #expect(Placement.pickScreen([], mode: .follow, fixed: nil, pointerOn: nil) == nil)
    }
}

@Suite struct PresenceTests {
    /// As measured on 20 December 2026, macOS 26.3.1: a MacBook Air's own screen and one beside it. The menu bar's
    /// window is there in full screen too, and the app's is no larger than one that fills the desktop.
    @Test func anAppInFullScreenIsToldFromOneThatFillsTheDesktop() {
        let own = Rect(x: 0, y: 0, w: 1470, h: 956), beside = Rect(x: 1470, y: 0, w: 1920, h: 1080)
        let bars = [SeenWindow(.menuBar, Rect(x: 0, y: 0, w: 1470, h: 33)),
                    SeenWindow(.menuBar, Rect(x: 1470, y: 0, w: 1920, h: 30))]
        let filled = bars + [SeenWindow(.app, Rect(x: 0, y: 33, w: 1470, h: 923)),
                             SeenWindow(.app, Rect(x: 1470, y: 30, w: 1920, h: 1050))]
        let backdrop = [SeenWindow(.fullscreenBackdrop, own)]
        #expect(!PresenceRules.isFullscreen(filled, on: own))
        #expect(PresenceRules.isFullscreen(filled + backdrop, on: own))
        #expect(!PresenceRules.isFullscreen(filled + backdrop, on: beside), "only the screen it is on")
        // Two apps side by side in full screen: neither covers the screen alone.
        let halves = [SeenWindow(.app, Rect(x: 0, y: 33, w: 734, h: 923)), SeenWindow(.app, Rect(x: 736, y: 33, w: 734, h: 923))]
        #expect(PresenceRules.isFullscreen(bars + halves + backdrop, on: own))
        // Without a menu bar's window, a covered screen is enough; an empty one is not.
        #expect(PresenceRules.isFullscreen([SeenWindow(.app, own)], on: own) && !PresenceRules.isFullscreen([], on: own))
    }

    @Test func fullscreenHidesOnlyWhenAsked() {
        var c = IslandConfig()
        #expect(PresenceRules.presence(fullscreen: true, paused: false, cfg: c) == .hidden)
        #expect(PresenceRules.presence(fullscreen: false, paused: false, cfg: c) == .normal)
        c.hideInFullscreen = false
        #expect(PresenceRules.presence(fullscreen: true, paused: false, cfg: c) == .normal)
        #expect(PresenceRules.presence(fullscreen: false, paused: true, cfg: c) == .hidden)
    }

    @Test func theRestingSizeFollowsWhatIsGoingOn() {
        #expect(PresenceRules.restSize(live: false, idle: .clock, musicLine: false, musicTitle: false) == .idle)
        #expect(PresenceRules.restSize(live: false, idle: .pill, musicLine: false, musicTitle: false) == .collapsed)
        #expect(PresenceRules.restSize(live: false, idle: .line, musicLine: false, musicTitle: false) == .slim)
        #expect(PresenceRules.restSize(live: false, idle: .hidden, musicLine: false, musicTitle: true) == .slim)
        #expect(PresenceRules.restSize(live: true, idle: .hidden, musicLine: false, musicTitle: false) == .collapsed)
        #expect(PresenceRules.restSize(live: true, idle: .clock, musicLine: false, musicTitle: true) == .music)
        #expect(PresenceRules.restSize(live: true, idle: .clock, musicLine: true, musicTitle: true) == .slim)
    }

    @Test func onlyTheAutomaticClockGivesWayWhereTheIconsCantBeSeen() {
        #expect(Idle.auto.resolved(seesIcons: true) == .clock && Idle.auto.resolved(seesIcons: false) == .line)
        for chosen in [Idle.clock, .line, .pill, .hidden] { #expect(chosen.resolved(seesIcons: false) == chosen) }
    }

    @Test func onlyAHiddenIdleIslandIsUnseen() {
        #expect(PresenceRules.unseen(.slim, live: false, idle: .hidden))
        #expect(!PresenceRules.unseen(.slim, live: false, idle: .line))
        #expect(!PresenceRules.unseen(.slim, live: true, idle: .hidden))
        #expect(!PresenceRules.unseen(.idle, live: false, idle: .hidden))
    }

    /// Feeds the dwell one pointer state after another; what it answered each time.
    func feed(_ d: inout HoverDwell, _ steps: [(inside: Bool, at: UInt64)], delay: Int) -> [Bool] {
        steps.map { d.update(inside: $0.inside, nowMs: $0.at, delayMs: delay) }
    }

    @Test func thePointerHasToRestBeforeTheIslandOpens() {
        var d = HoverDwell()
        let fired = feed(&d, [(true, 1000), (true, 1200), (true, 1250), (true, 1300), (false, 1400), (true, 1500),
                              (true, 1750)], delay: 250)
        // Once per stay, a quarter of a second after the pointer came.
        #expect(fired == [false, false, true, false, false, false, true])
    }

    @Test func afterClosingThePointerMustLeaveFirst() {
        var d = HoverDwell()
        d.blockUntilLeave()
        let fired = feed(&d, [(true, 0), (true, 5000), (false, 5100), (true, 5200)], delay: 0)
        #expect(fired == [false, false, false, true])
    }

    @Test func aThinLineCatchesThePointerInAWiderStrip() {
        let line = Rect(x: 660, y: 0, w: 60, h: 2)
        #expect(PresenceRules.catchZone(line) == Rect(x: 630, y: 0, w: 120, h: 6))
        let pill = Rect(x: 600, y: 0, w: 200, h: 34)
        #expect(PresenceRules.catchZone(pill) == pill)
    }
}

@Suite struct MotionTests {
    @Test func whileTheIslandOpensItsTabIsAPictureUnlessSomethingChanged() {
        func rule(opening: Bool = true, tabMoves: Bool = false, have: Bool = true, frame: Bool = true, samePointer: Bool = true) -> MovingContent {
            MovingContent.rule(opening: opening, tabMoves: tabMoves, have: have, frame: frame, samePointer: samePointer)
        }
        #expect(rule() == .kept)
        #expect(rule(have: false) == .pictured, "the first frame, or somebody asked for a new draw")
        #expect(rule(frame: false) == .pictured, "a draw that was asked for shows what is so now")
        #expect(rule(samePointer: false) == .pictured, "what the pointer is on lights up")
        #expect(rule(tabMoves: true) == .drawn, "a list that glides is drawn in every frame")
        #expect(rule(opening: false) == .drawn, "at its size, closing, or closed")
        #expect(rule(opening: false, have: false, frame: false) == .drawn)
    }

    @Test func aSpringArrivesAndStops() {
        var s = Spring(0)
        s.target = 100
        var steps = 0
        while !s.settled, steps < 600 { s.step(1.0 / 60); steps += 1 }
        #expect(s.value == 100)
        #expect(steps < 120, "under two seconds")
    }

    @Test func aStalledFrameDoesNotThrowASpringOff() {
        var s = Spring(0)
        s.target = 100
        s.step(5)
        #expect(s.value.isFinite && s.value >= 0 && s.value < 200)
    }

    @Test func scrollingStaysWithinTheContent() {
        var s = Scroll()
        s.fit(content: 500, view: 200)
        s.wheel(1000)
        for _ in 0..<200 { s.step(1.0 / 60) }
        #expect(s.offset == 300)
        s.wheel(-5000)
        for _ in 0..<200 { s.step(1.0 / 60) }
        #expect(s.offset == 0)
        s.fit(content: 100, view: 200)
        s.wheel(50)
        #expect(s.offset == 0, "nothing to scroll")
    }

    @Test func revealScrollsJustFarEnough() {
        var s = Scroll()
        s.fit(content: 1000, view: 200)
        s.reveal(top: 400, height: 40, view: 200)
        #expect(s.spring.target == 240)
        s.reveal(top: 100, height: 40, view: 200)
        #expect(s.spring.target == 100)
    }

    @Test func clicksGoToWhatWasDrawnLast() {
        var m = HitMap()
        m.add(HitRegion(rect: Rect(x: 0, y: 0, w: 100, h: 100), action: Action("row", "1")))
        m.add(HitRegion(rect: Rect(x: 80, y: 0, w: 20, h: 20), action: Action("delete", "1")))
        #expect(m.at(90, 10)?.action == Action("delete", "1"))
        #expect(m.at(10, 10)?.action == Action("row", "1"))
        #expect(m.at(200, 10) == nil)
        m.pushClip(Rect(x: 0, y: 0, w: 50, h: 50))
        m.add(HitRegion(rect: Rect(x: 40, y: 40, w: 40, h: 40), action: Action("clipped")))
        m.add(HitRegion(rect: Rect(x: 60, y: 60, w: 10, h: 10), action: Action("outside")))
        m.popClip()
        #expect(m.region(id: "clipped")?.rect == Rect(x: 40, y: 40, w: 10, h: 10))
        #expect(m.region(id: "outside") == nil)
        #expect(Action(parsing: "open:note-4") == Action("open", "note-4"))
        #expect(Action(parsing: "close") == Action("close"))
    }
}
