import SwiftUI

/// Colours by role. The interface is always dark and monochrome. Colour appears only with a meaning.
/// One muted hue, the guide, leads the eye to small details: small texts, counts and small arrows. Never a button or a large number.
enum Palette {
    static let backdrop = Color(.backdrop)
    static let backdropGlow = Color(.backdropGlow)
    static let card = Color(.card)
    static let control = Color(.control)
    /// The same in every contrast mode, because it has to match the background of the clips.
    static let demoBackdrop = Color(.demoBackdrop)
    static let caption = Color(.caption)
    static let onAccent = Color(.onAccent)
    static let onAccentCaption = Color(.onAccentCaption)
    static let guide = Color(.guide)
    /// The guide on the light card.
    static let onAccentGuide = Color(.onAccentGuide)
    /// A switch that is on. Grey enough for its white knob to stand out.
    static let switchOn = Color(.switchOn)
    /// Behind a main button that is disabled, where its glass lets the background through.
    static let unavailableAction = Color(.unavailableAction)
    static let error = Color.red
}
