import Testing
@testable import ConduCore

@Suite struct TabRowTests {
    private func open(_ screen: ScreenInfo, width: Double = 660) -> IslandLayout {
        var c = IslandConfig()
        c.expandedW = width
        return Placement.layout(screen, c, .expanded)
    }

    @Test func everyTabHasAPlaceOfItsOwnOnEveryMacAndNoneIsUnderTheNotch() {
        for screen in Screens.all {
            let notch = Rect(x: screen.notchX, y: 0, w: screen.notchWidth, h: screen.notchHeight)
            for width in [520.0, 660, 1000] {
                let l = open(screen, width: width)
                for n in 1...PanelID.standard.count {
                    let places = TabRow.places(n, l.tabRooms)
                    #expect(places.count == n)
                    for (a, b) in zip(places, places.dropFirst()) { #expect(a.maxX <= b.x + 0.01, "\(screen.id) \(width) \(n)") }
                    for p in places {
                        #expect(p.w >= 17 && l.body.holds(p), "\(screen.id) \(width) \(n): \(p)")
                        if screen.hasNotch { #expect(!p.offset(dx: l.rect.x, dy: 0).intersects(notch)) }
                    }
                }
            }
        }
        #expect(TabRow.places(0, open(Screens.airM2).tabRooms).isEmpty)
    }

    @Test func allFifteenHaveRoomToBeHitAtTheUsualWidth() {
        for screen in Screens.withNotch {
            let places = TabRow.places(15, open(screen).tabRooms)
            #expect(places.allSatisfy { $0.w >= 25 }, "\(screen.id): \(places.map(\.w).min() ?? 0)")
        }
    }

    @Test func aTabHasTheSameRoomWithANotchAndWithoutOne() {
        let notch = open(Screens.airM2), plain = open(Screens.airM1)
        #expect(notch.tabBody.w == 608 && notch.tabBody.h == 204)
        #expect(plain.tabBody.w == 608 && plain.tabBody.h == 204)
        #expect(notch.tabGround.y == 32 && plain.tabGround.y == Placement.tabRowH)
        #expect(notch.rect.h == 258)
    }
}
