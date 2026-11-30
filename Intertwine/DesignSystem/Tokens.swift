import SwiftUI
import UIKit
import CoreText

/// Colors from the Figma "Color" variable collection.
/// Each name matches the variable's iOS code syntax in Figma, and each color set in
/// Assets.xcassets has a Light and a Dark appearance, so the app follows the phone's setting.
/// To change a color, edit design-tokens.json and run scripts/generate_colors.py.
enum Palette {
    // Backgrounds
    static let bgCanvas = Color("colorBgCanvas")
    static let bgSurface = Color("colorBgSurface")
    static let bgSunken = Color("colorBgSunken")
    static let bgAccent = Color("colorBgAccent")
    static let bgAccentPressed = Color("colorBgAccentPressed")
    static let bgAccentSubtle = Color("colorBgAccentSubtle")
    static let bgDisabled = Color("colorBgDisabled")
    static let bgSuccess = Color("colorBgSuccess")
    static let bgError = Color("colorBgError")
    static let bgWarning = Color("colorBgWarning")

    // Text
    static let textPrimary = Color("colorTextPrimary")
    static let textSecondary = Color("colorTextSecondary")
    static let textTertiary = Color("colorTextTertiary")
    static let textOnAccent = Color("colorTextOnAccent")
    static let textDisabled = Color("colorTextDisabled")
    static let textSuccess = Color("colorTextSuccess")
    static let textError = Color("colorTextError")
    static let textWarning = Color("colorTextWarning")

    // Borders
    static let borderSubtle = Color("colorBorderSubtle")
    static let borderDefault = Color("colorBorderDefault")
    static let borderFocus = Color("colorBorderFocus")
    static let borderError = Color("colorBorderError")

    // Icons
    static let iconPrimary = Color("colorIconPrimary")
    static let iconInactive = Color("colorIconInactive")
}

/// Spacing scale from the Figma "Spacing & Radius" collection (8-point grid).
enum Space {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 40

    /// Left and right margin for screen content.
    static let screen: CGFloat = 24
}

/// Corner radii from the Figma "Spacing & Radius" collection.
enum Radius {
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
}

/// Type styles matching the Figma text styles.
/// Headings use Alegreya Sans, the same backup the website uses for Elido (which is
/// licensed for the web through Adobe Fonts, so it can't be bundled in the app).
/// Every style scales with Dynamic Type.
enum Typo {
    /// PostScript names of the heading font files in Fonts/.
    static let headingBold = "AlegreyaSans-Bold"
    static let headingMedium = "AlegreyaSans-Medium"

    static var hero: Font { heading(headingBold, 48, .largeTitle) }
    static var largeTitle: Font { heading(headingBold, 34, .largeTitle) }
    static var title1: Font { heading(headingBold, 28, .title1) }
    static var title2: Font { heading(headingBold, 22, .title2) }
    static var title3: Font { heading(headingMedium, 20, .title3) }

    private static func heading(_ name: String, _ size: CGFloat, _ style: UIFont.TextStyle) -> Font {
        Font(uiHeading(name, size, style))
    }

    static func uiHeading(_ name: String, _ size: CGFloat, _ style: UIFont.TextStyle) -> UIFont {
        _ = registerFonts
        // Alegreya's normal numbers dip below the line; ask for lining ones, like the website.
        let descriptor = UIFontDescriptor(fontAttributes: [
            .name: name,
            .featureSettings: [[
                UIFontDescriptor.FeatureKey.type: kNumberCaseType,
                UIFontDescriptor.FeatureKey.selector: kUpperCaseNumbersSelector,
            ]],
        ])
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }

    /// Loads the font files once, the first time a heading is drawn.
    private static let registerFonts: Void = {
        for file in ["AlegreyaSans_700Bold", "AlegreyaSans_500Medium"] {
            guard let url = Bundle.main.url(forResource: file, withExtension: "ttf") else {
                assertionFailure("Missing font \(file)")
                continue
            }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    static let headline = Font.headline
    static let body = Font.body
    static let subheadline = Font.subheadline
    static let footnote = Font.footnote
    static let caption = Font.caption
    static let button = Font.headline
}
