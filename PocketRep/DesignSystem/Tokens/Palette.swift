import SwiftUI

/// Colours by role. The interface is always dark and monochrome. Colour appears only with a meaning.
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
    static let error = Color.red
}
