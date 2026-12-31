import SwiftUI

/// One set in a list: its name, what to lift and how often.
struct SetRow<Mark: View>: View {
    let name: LocalizedStringResource
    let text: String
    let spoken: String
    @ViewBuilder let mark: Mark
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Next to each other while they fit on one line.
        ViewThatFits(in: .horizontal) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: Spacing.small) {
                    title.lineLimit(1)
                    Spacer(minLength: Spacing.small)
                    detail.lineLimit(1)
                    mark
                }
            }
            HStack(spacing: Spacing.small) {
                VStack(alignment: .leading) {
                    title
                    detail
                }
                Spacer(minLength: Spacing.small)
                mark
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(name))
        .accessibilityValue(Text(verbatim: spoken))
    }

    private var title: some View { Text(name).font(Typography.rowDetail).captionColor() }
    private var detail: some View { Text(verbatim: text).font(Typography.rowTitle.monospacedDigit()) }
}

extension SetRow where Mark == EmptyView {
    init(name: LocalizedStringResource, text: String, spoken: String) { self.init(name: name, text: text, spoken: spoken) { EmptyView() } }
}
