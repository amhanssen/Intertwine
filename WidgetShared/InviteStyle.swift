import SwiftUI

/// Shared by the app and the widget (WidgetShared is in both targets).
///
/// Invite designs: the look of guests' invite pages and of the invite card the couple sends.
/// Three ready-made designs (`InviteStyle`), or the couple's own (`InviteCustom`: two colors,
/// a heading font and a photo shape, saved as invite_style "custom"). Amanda can also set a
/// design she made for one wedding the same way ("by": "amanda"). The website has the same
/// rules (guest-site/invite.js): keep them in step.
enum InviteStyle: String, CaseIterable, Identifiable {
    case classic, garden, blush

    /// The saved design, or Classic for anything unknown (or nothing saved yet).
    init(_ raw: String?) { self = raw.flatMap(InviteStyle.init(rawValue:)) ?? .classic }

    var id: String { rawValue }

    var look: InviteLook {
        switch self {
        case .classic:
            InviteLook(id: rawValue, name: "Classic", blurb: "Cream and slate with a fine double border.",
                       bg: 0xFCF5E5, accent: 0x3F5562, text: 0x202B31, muted: 0x716C71, font: .modern, shape: .rect)
        case .garden:
            InviteLook(id: rawValue, name: "Garden", blurb: "Soft sage and an arched photo, for daytime and outdoors.",
                       bg: 0xF3F4EC, accent: 0x4D6B53, text: 0x1F2B22, muted: 0x6B6F67, font: .serif, shape: .arch)
        case .blush:
            InviteLook(id: rawValue, name: "Blush", blurb: "Warm rose, a round photo and graceful italics.",
                       bg: 0xFBF1EE, accent: 0x8E4A48, text: 0x3A2524, muted: 0x7A6866, font: .romantic, shape: .circle)
        }
    }
}

/// Heading fonts couples can choose. The website uses Elido, Alegreya, Cormorant Garamond and
/// Playfair Display; the app uses its bundled Alegreya Sans and the closest fonts built into iOS.
enum InviteFont: String, CaseIterable, Identifiable, Codable {
    case modern, serif, romantic, elegant
    var id: String { rawValue }

    var name: String {
        switch self {
        case .modern: "Modern"
        case .serif: "Classic serif"
        case .romantic: "Romantic italic"
        case .elegant: "Elegant"
        }
    }

    /// Both the app and the widget bundle Alegreya Sans Bold.
    func heading(_ size: CGFloat) -> Font {
        switch self {
        case .modern: .custom("AlegreyaSans-Bold", fixedSize: size)
        case .serif: .system(size: size, weight: .bold, design: .serif)
        case .romantic: .custom("Baskerville-SemiBoldItalic", fixedSize: size)
        case .elegant: .custom("Didot-Bold", fixedSize: size)
        }
    }
}

enum InviteShape: String, CaseIterable, Identifiable, Codable {
    case rect, arch, circle
    var id: String { rawValue }

    var name: String {
        switch self {
        case .rect: "Wide"
        case .arch: "Arch"
        case .circle: "Round"
        }
    }

    var blurb: String {
        switch self {
        case .rect: "Wide photo, double border"
        case .arch: "Arched photo, rounded border"
        case .circle: "Round photo, fine border"
        }
    }
}

/// A couple's own design as saved in `weddings.invite_custom`. Everything is optional so
/// anything odd in the database falls back to the starting design.
struct InviteCustom: Codable, Hashable {
    var bg: String?
    var accent: String?
    var font: String?
    var shape: String?
    /// "amanda" for a design Amanda made for this wedding.
    var by: String?
    var name: String?

    /// What "Make your own" starts from (same as the website's CUSTOM_START).
    static let start = InviteCustom(bg: "#FBF6EE", accent: "#6B4E71", font: "elegant", shape: "arch")

    var isAmandas: Bool { by == "amanda" }
}

/// The colors, heading font and photo shape for a wedding's invites. Colors are 0xRRGGBB.
struct InviteLook: Codable, Equatable {
    var id: String
    var name: String
    var blurb: String
    var bg: UInt32
    var accent: UInt32
    var text: UInt32
    var muted: UInt32
    var font: InviteFont
    var shape: InviteShape

    /// The look for a wedding: a ready-made design, or their own. Classic for anything unknown.
    init(style: String?, custom: InviteCustom?) {
        if style == "custom" { self = InviteLook(custom: custom ?? .start) } else { self = InviteStyle(style).look }
    }

    init(id: String, name: String, blurb: String, bg: UInt32, accent: UInt32, text: UInt32, muted: UInt32,
         font: InviteFont, shape: InviteShape) {
        self.id = id; self.name = name; self.blurb = blurb
        self.bg = bg; self.accent = accent; self.text = text; self.muted = muted
        self.font = font; self.shape = shape
    }

    /// A couple's own colors, made safe to read: a light background and an accent dark enough
    /// for white button text. Everything else is worked out from those two.
    init(custom: InviteCustom) {
        let start = InviteCustom.start
        var bg = RGB(custom.bg) ?? RGB(start.bg)!
        for _ in 0..<20 where bg.luminance < 0.75 { bg = bg.mix(.white, 0.15) }
        let accent = (RGB(custom.accent) ?? RGB(start.accent)!).readable(on: .white).readable(on: bg)
        let text = accent.mix(.black, 0.6).readable(on: bg)
        let amanda = custom.isAmandas
        self.init(id: "custom",
                  name: custom.name.flatMap { $0.isEmpty ? nil : $0 } ?? (amanda ? "Designed by Amanda" : "Your own design"),
                  blurb: amanda ? "Made just for you." : "Your colors, font and photo shape.",
                  bg: bg.hex, accent: accent.hex, text: text.hex, muted: text.mix(bg, 0.35).readable(on: bg).hex,
                  font: custom.font.flatMap(InviteFont.init(rawValue:)) ?? .elegant,
                  shape: custom.shape.flatMap(InviteShape.init(rawValue:)) ?? .arch)
    }

    // The card always uses these light colors, whatever the phone's appearance.
    var background: Color { Color(hex: bg) }
    var accentColor: Color { Color(hex: accent) }
    var textColor: Color { Color(hex: text) }
    var mutedColor: Color { Color(hex: muted) }

    func heading(_ size: CGFloat) -> Font { font.heading(size) }
}

/// A color as whole 0–255 numbers, worked out the same way as the website (guest-site/invite.js).
struct RGB: Equatable {
    var r: Double, g: Double, b: Double

    static let white = RGB(r: 255, g: 255, b: 255)
    static let black = RGB(r: 0, g: 0, b: 0)

    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    init(hex: UInt32) { self.init(r: Double((hex >> 16) & 0xFF), g: Double((hex >> 8) & 0xFF), b: Double(hex & 0xFF)) }

    /// "#RRGGBB", or nil for anything else.
    init?(_ string: String?) {
        guard let string, string.count == 7, string.hasPrefix("#"),
              let value = UInt32(string.dropFirst(), radix: 16) else { return nil }
        self.init(hex: value)
    }

    var hex: UInt32 { UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b) }
    var string: String { String(format: "#%06X", hex) }

    /// Moved toward `other` by `t` (0 = self, 1 = other), rounded like the website.
    func mix(_ other: RGB, _ t: Double) -> RGB {
        func m(_ a: Double, _ b: Double) -> Double { min(255, max(0, (a + (b - a) * t).rounded())) }
        return RGB(r: m(r, other.r), g: m(g, other.g), b: m(b, other.b))
    }

    var luminance: Double {
        func l(_ n: Double) -> Double { let s = n / 255; return s <= 0.03928 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4) }
        return 0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b)
    }

    func contrast(_ other: RGB) -> Double {
        let (x, y) = (max(luminance, other.luminance), min(luminance, other.luminance))
        return (x + 0.05) / (y + 0.05)
    }

    /// Darkened until it reads on `against` (WCAG 4.5:1).
    func readable(on against: RGB) -> RGB {
        var out = self
        for _ in 0..<20 where out.contrast(against) < 4.5 { out = out.mix(.black, 0.1) }
        return out
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
