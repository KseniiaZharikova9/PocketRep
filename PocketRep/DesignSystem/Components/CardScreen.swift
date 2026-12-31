import SwiftUI

/// A scrolling column of cards on the shared background.
struct CardScreen<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.large)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .screenBackdrop()
    }
}
