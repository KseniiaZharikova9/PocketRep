import SwiftUI

/// The one light card: the set to do now.
struct CurrentSetCard: View {
    let model: WorkoutViewModel
    let entry: WorkoutEntry
    let set: WorkoutDraft.Row
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            if dynamicTypeSize.isAccessibilitySize || !entry.exercise.usesWeight {
                fields(isColumn: dynamicTypeSize.isAccessibilitySize)
            } else {
                // Side by side while the numbers fit.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Spacing.medium) { fields(isColumn: true) }
                    VStack(alignment: .leading, spacing: Spacing.large) { fields(isColumn: false) }
                }
            }
            if let weight = set.weightKg, let detail = LoadText(load: entry.exercise.load, locale: locale).detail(weight) {
                Text(detail).font(Typography.caption).captionColor()
            }
            if entry.weightSuggestion.isFirstGuess, let weight = set.weightKg,
                let note = LoadText(load: entry.exercise.load, locale: locale).note(entry.exercise, weightKg: weight)
            {
                Text(note).font(Typography.caption).captionColor()
            }
            Button {
                model.completeSet()
            } label: {
                Label(.workoutSetDone, systemImage: Icon.selected)
            }
            .elementID(.setDone)
            .focusCardActionStyle()
        }
        .card(.focus)
    }

    @ViewBuilder private func fields(isColumn: Bool) -> some View {
        if entry.exercise.usesWeight {
            let text = LoadText(load: entry.exercise.load, locale: locale)
            StepperField(
                title: text.title, value: text.value(set.weightKg), isColumn: isColumn, isEmpty: set.weightKg == nil,
                onChange: model.changeWeight)
        }
        StepperField(
            title: entry.exercise.isTimed ? .workoutTime : .workoutReps,
            value: entry.exercise.isTimed ? Units.seconds(set.count, locale: locale) : Units.number(set.count, locale: locale),
            isColumn: isColumn, onChange: model.changeCount)
    }
}
