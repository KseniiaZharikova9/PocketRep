import SwiftUI

/// The one light card of the screen.
struct NextWorkoutCard: View {
    let caption: LocalizedStringResource
    let day: TrainingDay
    /// The day of the week the user wants to train on next.
    var trainingDay: Weekday?
    /// Opens the list of exercises. Nil during a workout, which has its own list.
    var onShowExercises: (() -> Void)?
    let action: LocalizedStringResource
    let onStart: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.card) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(caption).font(Typography.rowDetail).guideColor()
                Text(day.focus.title).font(Typography.screenTitle)
                if let trainingDay {
                    Text(.todayTrainingDay(day: trainingDay.title.string(in: locale))).font(Typography.rowDetail).captionColor()
                }
            }
            .accessibilityElement(children: .combine)
            ValuePair {
                if let onShowExercises {
                    Button(action: onShowExercises) { exerciseCount(opensList: true) }
                        .buttonStyle(.plain)
                        .elementID(.todayExercises)
                } else {
                    exerciseCount(opensList: false)
                }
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

    private func exerciseCount(opensList: Bool) -> some View {
        ValueWithCaption(
            value: Units.number(day.exercises.count, locale: locale), caption: .programFactExercises, font: Typography.mainValue,
            opensDetail: opensList
        )
        .contentShape(.rect)
    }
}
