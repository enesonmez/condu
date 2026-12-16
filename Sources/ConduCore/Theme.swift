// Colours of the island: the built-in sets, and how solid they are.

import Foundation

public struct RGBA: Equatable, Hashable, Codable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var a: UInt8

    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8 = 0xFF) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    /// "#RRGGBB" or "#RRGGBBAA".
    public init?(hex: String) {
        var s = Substring(hex.trimmingCharacters(in: .whitespaces))
        guard s.hasPrefix("#") else { return nil }
        s = s.dropFirst()
        guard s.count == 6 || s.count == 8, let v = UInt32(s, radix: 16) else { return nil }
        if s.count == 6 {
            self.init(UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF))
        } else {
            self.init(UInt8(v >> 24 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF))
        }
    }

    public var hex: String {
        a == 0xFF ? String(format: "#%02X%02X%02X", r, g, b) : String(format: "#%02X%02X%02X%02X", r, g, b, a)
    }

    public func alpha(_ factor: Double) -> RGBA {
        RGBA(r, g, b, UInt8(clamp(Double(a) * factor, 0, 255).rounded()))
    }

    /// How bright it looks, 0 to 1.
    public var luminance: Double {
        (0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)) / 255
    }

    public static let white = RGBA(0xFF, 0xFF, 0xFF)
    public static let black = RGBA(0, 0, 0)
}

public enum Backdrop: String, Equatable {
    case glass, solid
}

public struct Theme: Equatable {
    public var backdrop: Backdrop
    public var tint: RGBA
    public var text: RGBA
    public var subtext: RGBA
    public var accent: RGBA
    /// The user chose how solid it is: used as it is, even without a blur.
    public var chosen = false

    public static let defaultAccent = RGBA(0x2B, 0xE4, 0xEA)
    static let ink = RGBA(0x1C, 0x1C, 0x1E)

    public init(backdrop: Backdrop = .glass, tint: RGBA = RGBA(0x1C, 0x1C, 0x1E, 0x80), text: RGBA = .white,
                subtext: RGBA = RGBA(0xFF, 0xFF, 0xFF, 0x99), accent: RGBA = Theme.defaultAccent) {
        self.backdrop = backdrop
        self.tint = tint
        self.text = text
        self.subtext = subtext
        self.accent = accent
    }

    /// The least of `[island] opacity`: below it words get hard to read.
    public static let opacityMin = 20.0

    /// How solid it is, in percent.
    public var opacity: Double { (Double(tint.a) / 2.55).rounded() }

    /// The same colours, `percent` solid: all of it is one plain colour, less is glass.
    public func withOpacity(_ percent: Double) -> Theme {
        let a = UInt8((clamp(percent, Theme.opacityMin, 100) * 2.55).rounded())
        var t = self
        t.backdrop = a == 0xFF ? .solid : .glass
        t.tint = RGBA(tint.r, tint.g, tint.b, a)
        t.chosen = true
        return t
    }

    /// Whether its words are dark on a light ground.
    public var isLight: Bool { text.luminance < 0.5 }

    /// The theme whose colours come from the desktop's picture.
    public static let wallpaperName = "wallpaper"
    /// Picks black on a screen with a notch (so the island and the notch are one) and glass elsewhere.
    public static let autoName = "auto"

    /// The built-in sets, in the order Settings shows them.
    public static func builtins(wallpaper: Theme? = nil) -> [(name: String, theme: Theme)] {
        func solid(_ tint: RGBA) -> Theme { Theme(backdrop: .solid, tint: tint) }
        func glass(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ accent: RGBA) -> Theme {
            Theme(tint: RGBA(r, g, b, 0xB8), accent: accent)
        }
        return [
            (wallpaperName, wallpaper ?? Theme()),
            ("glass", Theme()),
            ("mono", Theme(tint: RGBA(0x1C, 0x1C, 0x1E, 0xB8), accent: RGBA(0xE5, 0xE5, 0xEA))),
            ("black", solid(RGBA(0, 0, 0))),
            ("graphite", solid(RGBA(0x2B, 0x2B, 0x2E))),
            ("light", Theme(tint: RGBA(0xF2, 0xF2, 0xF7, 0xB3), text: ink, subtext: RGBA(0x1C, 0x1C, 0x1E, 0x99))),
            ("ocean", glass(0x0B, 0x25, 0x3B, RGBA(0x66, 0xCC, 0xFF))),
            ("forest", glass(0x0F, 0x29, 0x1C, RGBA(0x83, 0xE3, 0xA2))),
            ("sunset", glass(0x35, 0x18, 0x14, RGBA(0xFF, 0xA5, 0x6E))),
            ("rose", glass(0x34, 0x13, 0x28, RGBA(0xFF, 0x98, 0xC8))),
            ("violet", glass(0x22, 0x18, 0x3A, RGBA(0xBE, 0xA6, 0xFF))),
        ]
    }

    /// A dark theme from a picture's main colour: that colour, darkened, as
    /// the tint, and a brighter one of the same hue as the accent.
    public static func fromPicture(_ c: RGBA) -> Theme {
        let (h, s, _) = hsv(c)
        let tint = rgb(h: h, s: min(s, 0.55), v: 0.20)
        let accent = rgb(h: h, s: clamp(s, 0.35, 0.60), v: 1.0)
        return Theme(tint: RGBA(tint.r, tint.g, tint.b, 0xB8), accent: accent)
    }

    static func hsv(_ c: RGBA) -> (h: Double, s: Double, v: Double) {
        let r = Double(c.r) / 255, g = Double(c.g) / 255, b = Double(c.b) / 255
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        var h = 0.0
        if d > 0 {
            if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) } else if mx == g { h = (b - r) / d + 2 } else { h = (r - g) / d + 4 }
            h *= 60
            if h < 0 { h += 360 }
        }
        return (h, mx == 0 ? 0 : d / mx, mx)
    }

    static func rgb(h: Double, s: Double, v: Double) -> RGBA {
        let c = v * s, x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1)), m = v - c
        let (r, g, b): (Double, Double, Double)
        switch h {
        case ..<60: (r, g, b) = (c, x, 0)
        case ..<120: (r, g, b) = (x, c, 0)
        case ..<180: (r, g, b) = (0, c, x)
        case ..<240: (r, g, b) = (0, x, c)
        case ..<300: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        func byte(_ v: Double) -> UInt8 { UInt8(clamp((v + m) * 255, 0, 255).rounded()) }
        return RGBA(byte(r), byte(g), byte(b))
    }
}
