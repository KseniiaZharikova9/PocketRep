import SwiftUI

/// Facts side by side, or under each other when the text is very large.
struct ValuePair<First: View, Second: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder let first: First
    @ViewBuilder let second: Second

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.medium))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.medium))
        layout {
            first
            second
        }
    }
}
