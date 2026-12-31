import SwiftUI

/// Offers another day when the same muscles were just trained. The user can always go on.
struct RecoveryNote: View {
    let day: TrainingDay
    let store: TrainingStore
    let workoutBuilder: NextWorkoutBuilder
    let workoutCoordinator: WorkoutCoordinator
    let now: Date

    var body: some View {
        switch workoutBuilder.recovery.advice(for: day, others: open, history: store.workouts, now: now) {
        case .instead(let other):
            VStack(alignment: .leading, spacing: Spacing.small) {
                Note(text: .recoveryInstead)
                Button(.recoveryOpenDay(day: other.id)) { workoutCoordinator.open(other) }.secondaryActionStyle()
            }
        case .restFirst: Note(text: .recoveryRestFirst)
        case nil: EmptyView()
        }
    }

    private var open: [TrainingDay] {
        guard let week = store.progress.currentWeek else { return [] }
        return store.progress.workouts(week: week).filter { $0.state == .upcoming }.map(\.day)
    }
}
