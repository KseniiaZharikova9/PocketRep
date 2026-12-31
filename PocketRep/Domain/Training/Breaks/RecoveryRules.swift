import Foundation

/// A gentle check that the same muscles get about two days. It never blocks a workout.
struct RecoveryRules: Sendable {
    enum Advice: Equatable, Sendable {
        /// Another day of this week trains muscles that are rested.
        case instead(TrainingDay)
        case restFirst
    }

    let catalog: ExerciseCatalog
    let numbers: TrainingRuleValues

    /// - Parameter others: the days of this week that are still to do.
    func advice(for day: TrainingDay, others: [TrainingDay], history: [WorkoutLog], now: Date) -> Advice? {
        let recent = history.prefix {
            now.timeIntervalSince($0.finishedAt) < numbers.hoursUntilMusclesAreRested * TimeConstants.secondsPerHour
        }
        let tired = Set(recent.flatMap(\.exercises).compactMap { catalog[$0.exerciseID]?.muscle }).intersection(MuscleGroup.main)
        func clashes(_ day: TrainingDay) -> Bool {
            let muscles = Set(day.exercises.compactMap { catalog[$0.exerciseID]?.muscle }).subtracting([.core])
            return muscles.intersection(tired).count > BreakConstants.tiredMusclesAcceptedInNextWorkout
        }
        guard clashes(day) else { return nil }
        return others.first { $0.id != day.id && !clashes($0) }.map(Advice.instead) ?? .restFirst
    }
}
