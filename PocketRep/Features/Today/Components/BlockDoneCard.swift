import SwiftUI

/// The results of the block, and what comes next: the same plan, or new answers first.
struct BlockDoneCard: View {
    let block: Int
    let results: BlockResults
    let catalog: ExerciseCatalog
    let onChange: () -> Void
    let onStart: () async -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.card) {
            Text(.todayBlockDone(block: block)).font(Typography.screenTitle)
            ValuePair {
                ValueWithCaption(
                    value: Units.number(results.finishedWorkouts, locale: locale), caption: .historySessions, font: Typography.mainValue)
            } second: {
                ValueWithCaption(value: Units.number(results.sets, locale: locale), caption: .summarySets, font: Typography.mainValue)
            }
            Text(.todayBlockDoneMessage).font(Typography.rowTitle)
            Button(.todayStartBlock(block: block + 1)) { Task { await onStart() } }
                .focusCardActionStyle()
                .elementID(.finishedBlockNext)
        }
        .card(.focus)
        Button(.blockChangeFirst, systemImage: Icon.edit, action: onChange).secondaryActionStyle()
        if !results.improvements.isEmpty {
            CardSection(title: .blockImproved) { ImprovementRows(improvements: results.improvements, catalog: catalog) }
        }
    }
}
