import SwiftUI

/// The workouts of one week with their marks. Tapping one shows what was done or what is planned.
struct WeekCard: View {
    let block: Int
    let week: Int
    let workouts: [BlockProgress.PlannedWorkout]
    let onOpen: (PlanRoute) -> Void
    let adjusted: (BlockProgress.PlannedWorkout) -> TrainingDay
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(workouts) { workout in
                if workout.id != workouts.first?.id { Divider() }
                Button {
                    onOpen(.workout(WorkoutPosition(block: block, week: week, day: workout.id)))
                } label: {
                    row(workout)
                }
                .buttonStyle(.plain)
                .elementID(.workout(week: week, day: workout.id))
            }
        }
        .padding(.vertical, -Spacing.small)
        .card()
    }

    private func row(_ workout: BlockProgress.PlannedWorkout) -> some View {
        HStack(spacing: Spacing.medium) {
            Image(systemName: workout.state.symbol).font(Typography.cardTitle).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(.programDayHeading(day: workout.id, focus: workout.day.focus.title.string(in: locale))).font(Typography.rowTitle)
                Text(detail(workout)).font(Typography.rowDetail).captionColor()
            }
            Spacer()
            Image(systemName: Icon.opensDetail).font(Typography.caption).captionColor().accessibilityHidden(true)
        }
        .padding(.vertical, Spacing.medium)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(workout.state.title))
    }

    private func detail(_ workout: BlockProgress.PlannedWorkout) -> LocalizedStringResource {
        guard workout.state != .done else { return workout.state.title }
        let day = adjusted(workout)
        return .programDaySummary(exercises: day.exercises.count, duration: Units.minutes(day.estimatedMinutes, locale: locale))
    }
}

private extension BlockProgress.State {
    var symbol: String {
        switch self {
        case .done: Icon.done
        case .next: Icon.next
        case .upcoming: Icon.notDone
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .done: .sessionDone
        case .next: .sessionNext
        case .upcoming: .sessionUpcoming
        }
    }
}
