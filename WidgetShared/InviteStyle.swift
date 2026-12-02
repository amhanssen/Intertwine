import SwiftUI

/// Shared by the app and the widget (WidgetShared is in both targets).
///
/// Invite templates: the look of guests' invite pages and of the invite card the couple sends.
/// Starter designs from the brand colors. The website has the same ones (guest-site/invite.js
/// and the [data-style] colors in styles.css): keep them in step.
enum InviteStyle: String, CaseIterable, Identifiable {
    case classic, garden, blush

    /// The saved design, or Classic for anything unknown (or nothing saved yet).
    init(_ raw: String?) { self = raw.flatMap(InviteStyle.init(rawValue:)) ?? .classic }

    var id: String { rawValue }

    var name: String {
        switch self {
        case .classic: "Classic"
        case .garden: "Garden"
        case .blush: "Blush"
        }
    }

    var blurb: String {
        switch self {
        case .classic: "Cream and slate with a fine double border."
        case .garden: "Soft sage and an arched photo, for daytime and outdoors."
        case .blush: "Warm rose, a round photo and graceful italics."
        }
    }

    // The card always uses these light colors, whatever the phone's appearance.
    var background: Color {
        switch self {
        case .classic: Color(hex: 0xFCF5E5)
        case .garden: Color(hex: 0xF3F4EC)
        case .blush: Color(hex: 0xFBF1EE)
        }
    }

    var accent: Color {
        switch self {
        case .classic: Color(hex: 0x3F5562)
        case .garden: Color(hex: 0x4D6B53)
        case .blush: Color(hex: 0x8E4A48)
        }
    }

    var text: Color {
        switch self {
        case .classic: Color(hex: 0x202B31)
        case .garden: Color(hex: 0x1F2B22)
        case .blush: Color(hex: 0x3A2524)
        }
    }

    var muted: Color {
        switch self {
        case .classic: Color(hex: 0x716C71)
        case .garden: Color(hex: 0x6B6F67)
        case .blush: Color(hex: 0x7A6866)
        }
    }

    /// Heading font in the widget, which has its own copy of Alegreya Sans (the app's is `heading`).
    func widgetHeading(_ size: CGFloat) -> Font {
        switch self {
        case .classic: .custom("AlegreyaSans-Bold", fixedSize: size)
        case .garden: .system(size: size, weight: .bold, design: .serif)
        case .blush: .custom("Baskerville-SemiBoldItalic", fixedSize: size)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
