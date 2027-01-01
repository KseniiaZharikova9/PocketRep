import SwiftUI
import Testing
@testable import PocketRep

/// Small texts need a contrast of at least 4.5 : 1 (WCAG 2.2, level AA).
@MainActor
struct PaletteTests {
    private static let leastContrast = 4.5

    private func luminance(_ color: Color, _ contrast: UIAccessibilityContrast) -> Double {
        let traits = UITraitCollection {
            $0.userInterfaceStyle = .dark; $0.accessibilityContrast = contrast
        }
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        UIColor(color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: nil)
        let linear = [red, green, blue].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    @Test(arguments: [UIAccessibilityContrast.normal, .high])
    func theGuideIsReadableOnEverySurface(contrast: UIAccessibilityContrast) {
        let pairs = [
            (Palette.guide, Palette.backdrop), (Palette.guide, Palette.backdropGlow), (Palette.guide, Palette.card),
            (Palette.guide, Palette.control), (Palette.onAccentGuide, Color.accentColor),
        ]
        for (text, surface) in pairs {
            let values = [luminance(text, contrast), luminance(surface, contrast)].sorted()
            #expect((values[1] + 0.05) / (values[0] + 0.05) >= Self.leastContrast, "\(text) on \(surface)")
        }
    }

    /// Parts of a control need at least 3 : 1.
    @Test(arguments: [UIAccessibilityContrast.normal, .high])
    func aSwitchThatIsOnStandsOut(contrast: UIAccessibilityContrast) {
        for other in [Color.white, Palette.card] {
            let values = [luminance(Palette.switchOn, contrast), luminance(other, contrast)].sorted()
            #expect((values[1] + 0.05) / (values[0] + 0.05) >= 3, "\(other)")
        }
    }
}
