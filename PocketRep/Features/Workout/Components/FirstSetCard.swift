import SwiftUI

/// Shown during the first rest of a new exercise, in place of the next set.
struct FirstSetCard: View {
    let onAnswer: (FirstSetAnswer) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.repsLeftQuestion).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            Text(.repsLeftHelp).font(Typography.rowDetail).captionColor()
            LazyVGrid(
                columns: Array(repeating: GridItem(spacing: Spacing.small), count: GridLayout.columnsOfAnswers), spacing: Spacing.small
            ) {
                ForEach(FirstSetAnswer.allCases, id: \.self) { answer in
                    Button(answer.title) { onAnswer(answer) }.focusCardActionStyle().elementID(.firstSetAnswer(answer.rawValue))
                }
            }
        }
        .card(.focus)
    }
}

/// One tap, or none: going on without an answer is fine.
struct RepsInReserveRow: View {
    let answer: RepsInReserveAnswer?
    let onAnswer: (RepsInReserveAnswer) -> Void

    var body: some View {
        CardSection(title: .spareQuestion) {
            ChipGroup(
                options: RepsInReserveAnswer.allCases, title: \.title, isSelected: { $0 == answer },
                elementID: { .repsInReserve($0.rawValue) }, onTap: onAnswer)
            Text(.spareHelp).font(Typography.caption).captionColor()
        }
    }
}
