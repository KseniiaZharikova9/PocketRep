import SwiftUI

/// Exercises with the result before and after.
struct ImprovementRows: View {
    let improvements: [WorkoutSummary.Improvement]
    let catalog: ExerciseCatalog
    @Environment(\.locale) private var locale

    var body: some View {
        ForEach(improvements) { item in
            if let exercise = catalog[item.exerciseID] {
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    Text(exercise.name).font(Typography.rowTitle)
                    Text(
                        .summaryChange(
                            before: SetText(exercise, locale: locale).line(item.before),
                            after: SetText(exercise, locale: locale).line(item.after))
                    )
                    .font(Typography.rowDetail.monospacedDigit())
                    .captionColor()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
