import SwiftUI

/// The planned sets of an exercise, the warm-up first and without a number.
struct PlannedSetList: View {
    let sets: [PlannedSet]
    let exercise: Exercise
    @Environment(\.locale) private var locale

    var body: some View {
        let text = SetText(exercise, locale: locale), hasWarmUp = sets.first?.kind == .warmUp
        VStack(spacing: Spacing.small) {
            ForEach(Array(sets.enumerated()), id: \.offset) { index, set in
                SetRow(
                    name: SetText.name(number: hasWarmUp ? index : index + 1, isWarmUp: set.kind == .warmUp),
                    text: text.line(count: set.count, weightKg: set.weightKg), spoken: text.spoken(count: set.count, weightKg: set.weightKg)
                )
            }
        }
    }
}
