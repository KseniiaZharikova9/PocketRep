import SwiftUI

/// The set to do now, or a done one whose numbers the user corrects.
struct CurrentSetPanel: View {
    let model: WorkoutViewModel
    let entry: WorkoutEntry
    let set: WorkoutDraft.Row
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(SetText.name(number: set.id, isWarmUp: set.isWarmUp)).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
                if let last = model.lastResult {
                    Text(.workoutLastTime(result: SetText(entry.exercise, locale: locale).list([last])))
                        .font(Typography.rowDetail.monospacedDigit())
                        .guideColor()
                }
            }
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
                if model.correctsDoneSet { Text(.workoutCorrected) } else { Label(.workoutSetDone, systemImage: Icon.selected) }
            }
            .elementID(.setDone)
            .focusCardActionStyle()
        }
    }

    @ViewBuilder private func fields(isColumn: Bool) -> some View {
        if entry.exercise.usesWeight {
            let text = LoadText(load: entry.exercise.load, locale: locale)
            StepperField(
                title: text.title, value: text.value(set.weightKg), isColumn: isColumn, isEmpty: set.weightKg == nil,
                typing: .decimal { model.enterWeight(text.weightKg(typed: $0)) }, onChange: model.changeWeight
            )
            .elementID(.weightField)
        }
        StepperField(
            title: entry.exercise.isTimed ? .workoutTime : .workoutReps,
            value: entry.exercise.isTimed ? Units.seconds(set.count, locale: locale) : Units.number(set.count, locale: locale),
            isColumn: isColumn, typing: .whole(model.enterCount), onChange: model.changeCount
        )
        .elementID(.repsField)
    }
}
