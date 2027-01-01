import SwiftUI

/// What was done in a workout, or what is planned for it.
struct TrainingDayDestinationView: View {
    let position: WorkoutPosition
    let store: TrainingStore
    let workoutBuilder: NextWorkoutBuilder
    let workoutCoordinator: WorkoutCoordinator
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let workout = store.workouts.first(where: { $0.position == position }) {
            FinishedWorkoutView(store: store, catalog: workoutBuilder.catalog, id: workout.id)
        } else if position.block == store.plan.block, let day = store.plan.schedule.days.first(where: { $0.id == position.day }) {
            let model = TrainingDayViewModel(
                day: day, week: position.week, plan: store.plan, history: store.workouts,
                workoutBuilder: workoutBuilder, now: workoutCoordinator.now())
            TrainingDayView(model: model, action: model.canStart ? workoutCoordinator.action(for: day) : nil) {
                workoutCoordinator.open(day)
            }
        } else {
            // The plan changed in another tab, and this workout is no longer in it.
            Color.clear.onAppear { dismiss() }
        }
    }
}
