import SwiftUI

/// Shown during the first rest of a new exercise, in place of the next set.
struct FirstSetQuestion: View {
    let onAnswer: (FirstSetAnswer) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The largest words do not fit into half a card.
    private var columns: Int { dynamicTypeSize.isAccessibilitySize ? 1 : GridLayout.columnsOfAnswers }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.repsLeftQuestion).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            Text(.repsLeftHelp).font(Typography.rowDetail).captionColor()
            LazyVGrid(
                columns: Array(repeating: GridItem(spacing: Spacing.small), count: columns), spacing: Spacing.small
            ) {
                ForEach(FirstSetAnswer.allCases, id: \.self) { answer in
                    Button(answer.title) { onAnswer(answer) }.focusCardActionStyle().elementID(.firstSetAnswer(answer.rawValue))
                }
            }
        }
    }
}

/// One tap, or none: going on without an answer is fine.
struct RepsInReserveQuestion: View {
    let onAnswer: (RepsInReserveAnswer) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.spareQuestion).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            Text(.spareHelp).font(Typography.rowDetail).captionColor()
            FlowLayout(spacing: Spacing.small) {
                ForEach(RepsInReserveAnswer.allCases, id: \.self) { answer in
                    Button(answer.title) { onAnswer(answer) }.focusCardSmallActionStyle().elementID(.repsInReserve(answer.rawValue))
                }
            }
        }
    }
}
