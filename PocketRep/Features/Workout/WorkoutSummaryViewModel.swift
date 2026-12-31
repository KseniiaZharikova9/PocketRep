import Observation

@MainActor
@Observable
final class WorkoutSummaryViewModel {
    struct Row: Identifiable {
        let exercise: Exercise
        let before: SetLog
        let after: SetLog
        var id: Exercise.ID { exercise.id }
    }

    enum Next: Equatable {
        case workout(TrainingDay)
        case newWeek(Int, TrainingDay)
        case blockDone
    }

    let summary: WorkoutSummary
    let catalog: ExerciseCatalog
    let improvements: [Row]
    private(set) var effort: Effort?

    private var workout: WorkoutLog
    private let store: TrainingStore

    init(workout: WorkoutLog, earlierWorkouts: [WorkoutLog], store: TrainingStore, catalog: ExerciseCatalog) {
        self.workout = workout
        self.store = store
        self.catalog = catalog
        let summary = WorkoutSummary(workout: workout, earlierWorkouts: earlierWorkouts, catalog: catalog)
        self.summary = summary
        improvements = summary.improvements.compactMap { item in
            catalog[item.exerciseID].map { Row(exercise: $0, before: item.before, after: item.after) }
        }
    }

    var walks: [WalkState] { workout.record?.walks ?? [] }

    var next: Next {
        let progress = store.progress
        guard let week = progress.currentWeek, let day = progress.nextDay else { return .blockDone }
        return progress.startsNewWeek ? .newWeek(week, day) : .workout(day)
    }

    /// Tapping the chosen answer again takes it back.
    func rate(_ new: Effort) async {
        var rated = workout
        rated.effort = effort == new ? nil : new
        guard await store.update(rated) else { return }
        workout = rated
        effort = rated.effort
    }
}
