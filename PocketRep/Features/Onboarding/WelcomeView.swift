import SwiftUI

struct WelcomeView: View {
    var onBringBack: (() async -> Void)?
    let onStart: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var heroShare: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? Artwork.welcomeShareLargeText : Artwork.welcomeShare
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                BarbellView()
                    .containerRelativeFrame(.vertical) { height, _ in height * heroShare }
                    .padding(.horizontal, -Spacing.large)
                Text(.welcomeTitle).font(Typography.hero).accessibilityAddTraits(.isHeader)
                Text(.welcomeMessage).foregroundStyle(Palette.caption)
                if let onBringBack { PreviousPlanCard(text: .earlierPlanWaiting, onBringBack: onBringBack) }
                if dynamicTypeSize.isAccessibilitySize { action }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.large)
        }
        .scrollBounceBehavior(.basedOnSize)
        .screenBackdrop()
        .backButtonTitle(.navigationBack)
        .bottomAction {
            if !dynamicTypeSize.isAccessibilitySize { action }
        }
    }

    private var action: some View {
        Button(.welcomeStart, action: onStart).primaryActionStyle().elementID(.begin)
    }
}
