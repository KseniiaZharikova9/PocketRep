import SwiftUI

/// Asks once about an empty bar, or offers the barbell after good dumbbell results.
struct EmptyBarCard: View {
    let isEarned: Bool
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(isEarned ? .barCheckEarnedTitle : .barCheckTitle).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            Note(text: isEarned ? .barCheckEarnedMessage : .barCheckMessage)
            Button(.barCheckOpen, action: onOpen).secondaryActionStyle()
        }
        .card()
    }
}
