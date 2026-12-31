import SwiftUI

/// The one light card of the screen.
struct NextWorkoutCard: View {
    let caption: LocalizedStringResource
    let day: TrainingDay
    let action: LocalizedStringResource
    let onStart: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.card) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(caption).font(Typography.rowDetail).captionColor()
                Text(day.focus.title).font(Typography.screenTitle)
            }
            .accessibilityElement(children: .combine)
            ValuePair {
                ValueWithCaption(
                    value: Units.number(day.exercises.count, locale: locale), caption: .programFactExercises, font: Typography.mainValue)
            } second: {
                ValueWithCaption(
                    value: Units.minutes(day.estimatedMinutes, locale: locale), caption: .programFactDuration, font: Typography.mainValue)
            }
            if let walks = day.walks {
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    ForEach(Walks.Place.allCases, id: \.self) { place in walks[place].map { WalkLine(place: place, walk: $0) } }
                }
            }
            Button(action, action: onStart).focusCardActionStyle().elementID(.resumeWorkout)
        }
        .card(.focus)
    }
}
