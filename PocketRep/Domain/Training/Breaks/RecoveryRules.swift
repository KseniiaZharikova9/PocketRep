import Foundation

/// A gentle check that the same muscles get about two days. It never blocks a workout.
struct RecoveryRules: Sendable {
    let catalog: ExerciseCatalog
    let numbers: TrainingRuleValues

    func advisesRest(before day: TrainingDay, history: [WorkoutLog], now: Date) -> Bool {
        let recent = history.prefix {
            now.timeIntervalSince($0.finishedAt) < numbers.hoursUntilMusclesAreRested * TimeConstants.secondsPerHour
        }
        let tired = Set(recent.flatMap(\.exercises).compactMap { catalog[$0.exerciseID]?.muscle }).intersection(MuscleGroup.main)
        let muscles = Set(day.exercises.compactMap { catalog[$0.exerciseID]?.muscle }).subtracting([.core])
        return muscles.intersection(tired).count > BreakConstants.tiredMusclesAcceptedInNextWorkout
    }
}
