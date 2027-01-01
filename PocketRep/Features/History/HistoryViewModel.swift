import Observation

/// Keeps the results of every exercise, so they are worked out once for each change of the log and not on every redraw.
@MainActor
@Observable
final class HistoryViewModel {
    private(set) var exercises: [ExerciseHistory] = []

    let store: TrainingStore
    let catalog: ExerciseCatalog

    init(store: TrainingStore, catalog: ExerciseCatalog) {
        self.store = store
        self.catalog = catalog
    }

    /// The whole log is read, so it happens away from the main actor.
    func updateExercises() async {
        let histories = await Self.histories(in: store.workouts, catalog: catalog)
        if !Task.isCancelled { exercises = histories }
    }

    @concurrent private static func histories(in workouts: [WorkoutLog], catalog: ExerciseCatalog) async -> [ExerciseHistory] {
        ExerciseHistory.all(in: workouts, catalog: catalog)
    }
}
