import SwiftUI

/// The one light card of the screen.
struct NextWorkoutCard: View {
    let caption: LocalizedStringResource
    let day: TrainingDay
    let catalog: ExerciseCatalog
    /// The day of the week the user wants to train on next.
    var trainingDay: Weekday?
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
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                ForEach(day.exercises.compactMap { catalog[$0.exerciseID] }) { Text($0.name).font(Typography.rowTitle) }
            }
            Text(.programDaySummary(exercises: day.exercises.count, duration: Units.minutes(day.estimatedMinutes, locale: locale)))
                .font(Typography.rowDetail).captionColor()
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
