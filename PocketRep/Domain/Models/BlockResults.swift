import Foundation

/// What one finished block brought. Only recorded numbers.
struct BlockResults: Equatable, Sendable {
    let finishedWorkouts: Int
    let sets: Int
    /// From the first to the last workout with the exercise, on the same machine. Weight and repetitions count together.
    let improvements: [WorkoutSummary.Improvement]

    init(block: Int, workouts: [WorkoutLog], catalog: ExerciseCatalog) {
        let own = workouts.filter { $0.position.block == block }
        finishedWorkouts = own.count
        sets = own.flatMap(\.exercises).reduce(0) { $0 + $1.sets.count }
        improvements = ExerciseHistory.all(in: own, catalog: catalog, best: .strongest).compactMap { history in
            guard let machine = history.machines.first, let first = history.results(machine: machine).first,
                let record = history.record(machine: machine), record != first
            else { return nil }
            return WorkoutSummary.Improvement(exerciseID: history.id, before: first.best, after: record.best)
        }
    }
}
