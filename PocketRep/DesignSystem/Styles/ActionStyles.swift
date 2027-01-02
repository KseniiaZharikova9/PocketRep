import SwiftUI

extension View {
    /// The one main button of a screen: a large, full-width, filled capsule.
    func primaryActionStyle() -> some View {
        buttonStyle(.glassProminent)
            .controlSize(.large)
            .buttonSizing(.flexible)
            .foregroundStyle(Palette.onAccent)
            .modifier(PrimaryActionSurface())
    }

    /// The main button on the light card: black, full width.
    func focusCardActionStyle() -> some View { buttonStyle(FocusCardButtonStyle()) }

    /// A smaller button on the light card, next to others.
    func focusCardSmallActionStyle() -> some View { buttonStyle(FocusCardSmallButtonStyle()) }

    /// Same size as the main action, without its weight.
    func secondaryActionStyle() -> some View {
        buttonStyle(.glass)
            .controlSize(.large)
            .buttonSizing(.flexible)
    }

    /// Hides the content that scrolls behind a button of glass. A disabled one is see-through even when it is prominent.
    func solidCapsule() -> some View { background(Palette.card, in: .capsule) }

    /// Keeps the main action in reach above the bottom edge while the content scrolls behind it.
    func bottomAction(@ViewBuilder content: () -> some View) -> some View {
        safeAreaBar(edge: .bottom, spacing: Spacing.medium) {
            VStack(spacing: Spacing.medium, content: content)
                .padding(.horizontal, Spacing.large)
                .padding(.bottom, Spacing.small)
        }
        // The buttons have their own surface. The effect would draw a strip behind them and blur a bright card into a glow.
        .scrollEdgeEffectHidden(for: .bottom)
    }
}

/// The glass of a disabled button is light grey on iOS 27 and almost clear on iOS 26, where its dark text needs a lighter surface.
private struct PrimaryActionSurface: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    private var surface: Color {
        if #available(iOS 27, *) { return Palette.card }
        return isEnabled ? Palette.card : Palette.unavailableAction
    }

    func body(content: Content) -> some View { content.background(surface, in: .capsule) }
}

private struct FocusCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.sectionTitle)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.comfortable)
            .padding(.horizontal, Spacing.large)
            .foregroundStyle(Color.accentColor)
            .background(Palette.onAccent, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? Opacity.pressed : 1)
    }
}

private struct FocusCardSmallButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.sectionTitle)
            .padding(.horizontal, Spacing.large)
            .frame(minWidth: TouchTarget.comfortable, minHeight: TouchTarget.minimum)
            .background(.foreground.opacity(Opacity.controlOnFocus), in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? Opacity.pressed : 1)
    }
}
