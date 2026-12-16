import AppKit
import Testing
@testable import ConduCore
@testable import ConduKit

@Suite struct Shots {
    @Test func aTabThatIsNotBuiltYetSaysSo() {
        let host = FakeHost()
        Draw.panel(ComingPanel(id: .music, host: host), "shell/coming")
        Draw.panel(ComingPanel(id: .music, host: host), "shell/coming-narrow", w: Draw.narrow.w)
    }

    @Test func theTabRowFitsEveryNumberOfTabs() {
        let host = FakeHost()
        for n in [1, 5, 15] {
            let order = Array(PanelID.standard.prefix(n))
            let p = Draw.panel(ComingPanel(id: order[0], host: host), "shell/tabs-\(n)", w: Draw.narrow.w, order: order)
            for id in order { #expect(p?.hits.region(for: Action("tab", id.rawValue)) != nil) }
        }
    }

    @Test func everyThemeDrawsReadableText() {
        for (name, theme) in Theme.builtins() {
            let host = FakeHost(theme: name)
            Draw.panel(ComingPanel(id: .notes, host: host), "themes/\(name)", theme: theme)
            // Text has to stand out from what is behind it.
            let contrast = abs(theme.text.luminance - theme.tint.luminance)
            #expect(contrast > 0.35, "\(name): text \(theme.text.hex) on \(theme.tint.hex)")
        }
    }

    @Test func popupsDrawOnANotchAndWithoutOne() {
        let theme = Theme.builtins().first { $0.name == "black" }!.theme
        let notch = ScreenInfo(id: "1", width: 1470, height: 956, notchX: 646, notchWidth: 179, notchHeight: 32, menuBarHeight: 33)
        let plain = ScreenInfo(id: "2", width: 1920, height: 1080, menuBarHeight: 24)
        let popups = [
            Popup(kind: .level(0.62), symbols: ["speaker.wave.2.fill"], title: "Volume"),
            Popup(kind: .word, symbols: ["capslock.fill"], title: "Caps Lock on"),
            Popup(kind: .message, symbols: ["bell.fill"], title: "Stand-up with the whole team", body: "In 5 minutes, room 4"),
        ]
        for (name, screen) in [("notch", notch), ("plain", plain)] {
            for (i, popup) in popups.enumerated() {
                let layout = Placement.layout(screen, IslandConfig(), popup.size)
                let image = Draw.picture("popups/\(name)-\(i)", w: layout.rect.w, h: layout.rect.h, theme: theme) { p in
                    p.fill(Rect(x: 0, y: 0, w: layout.rect.w, h: layout.rect.h), theme.tint.alpha(1))
                    PopupDrawing.draw(p, popup, layout, notch: screen.hasNotch && layout.hanging)
                }
                #expect(image.map(Draw.colours) ?? 0 > 2)
            }
        }
    }
}
