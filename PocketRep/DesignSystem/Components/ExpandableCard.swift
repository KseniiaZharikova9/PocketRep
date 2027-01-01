import SwiftUI

/// A card that shows only its title until the user wants to know more.
struct ExpandableCard<Content: View>: View {
    let title: LocalizedStringResource
    let elementID: ElementID
    @ViewBuilder let content: Content
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy) { isExpanded.toggle() }
            } label: {
                HStack {
                    Text(title).font(Typography.sectionTitle).frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: isExpanded ? Icon.closesDetail : Icon.opensMore).font(Typography.caption).guideColor()
                        .accessibilityHidden(true)
                }
                .frame(minHeight: TouchTarget.minimum)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .elementID(elementID)
            if isExpanded { content }
        }
        .padding(.vertical, -Spacing.small)
        .card()
    }
}
