import SwiftUI

/// A card with a heading for a group of choices or values.
struct CardSection<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(title).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
            content
        }
        .card()
    }
}
