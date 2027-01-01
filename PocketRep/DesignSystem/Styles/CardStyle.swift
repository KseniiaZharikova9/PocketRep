import SwiftUI

extension EnvironmentValues {
    /// Set by the surface under the text. Buttons fade `.secondary`, which would break the contrast.
    @Entry var captionColor = Palette.caption
    @Entry var guideColor = Palette.guide
}

/// Quiet text in the colour that suits the surface it is on.
private struct CaptionColor: ViewModifier {
    @Environment(\.captionColor) private var color
    func body(content: Content) -> some View { content.foregroundStyle(color) }
}

/// A small detail to look at first, in the guide colour that suits the surface it is on.
private struct GuideColor: ViewModifier {
    @Environment(\.guideColor) private var color
    func body(content: Content) -> some View { content.foregroundStyle(color) }
}

extension View {
    func captionColor() -> some View { modifier(CaptionColor()) }
    /// For small texts, counts and arrows only. Something else has to say the same without colour.
    func guideColor() -> some View { modifier(GuideColor()) }
}

enum CardProminence {
    case standard
    /// Near-white. At most one on a screen, for the most important thing.
    case focus
}

extension View {
    /// The same soft glow at the top of every screen.
    func screenBackdrop() -> some View {
        background {
            LinearGradient(colors: [Palette.backdropGlow, Palette.backdrop], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
    }

    /// Text and captions inside get colours that are readable on the card.
    func card(_ prominence: CardProminence = .standard) -> some View {
        let isFocus = prominence == .focus
        return frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.card)
            .foregroundStyle(isFocus ? Palette.onAccent : Color.accentColor)
            .environment(\.captionColor, isFocus ? Palette.onAccentCaption : Palette.caption)
            .environment(\.guideColor, isFocus ? Palette.onAccentGuide : Palette.guide)
            .background(isFocus ? Color.accentColor : Palette.card, in: .rect(cornerRadius: CornerRadius.card))
            .contentShape(.rect(cornerRadius: CornerRadius.card))
    }
}
