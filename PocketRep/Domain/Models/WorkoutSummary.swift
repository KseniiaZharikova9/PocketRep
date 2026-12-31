import Foundation

/// What a finished workout says when compared with the ones before it. Only recorded numbers.
struct WorkoutSummary: Equatable, Sendable {
    struct Improvement: Equatable, Identifiable, Sendable {
        let exerciseID: Exercise.ID
        let before: SetLog
        let after: SetLog
        var id: Exercise.ID { exerciseID }
    }

    /// Without the warm-up sets.
    let setCount: Int
    let exercises: [DoneExercise]
    let minutes: Int?
    let improvements: [Improvement]
    /// Whether any exercise was done before, so there was something to compare with.
    let hasComparison: Bool

    struct DoneExercise: Equatable, Sendable {
        let exerciseID: Exercise.ID
        let sets: [WorkoutLog.DoneSet]
    }

    init(workout: WorkoutLog, earlierWorkouts: [WorkoutLog], catalog: ExerciseCatalog) {
        exercises = workout.exercises.map { DoneExercise(exerciseID: $0.exerciseID, sets: workout.doneSets(of: $0)) }
        setCount = workout.exercises.reduce(0) { $0 + $1.sets.count }
        let length = workout.finishedAt.timeIntervalSince(workout.startedAt) - (workout.record?.pausedSeconds ?? 0)
        minutes =
            length <= WorkoutConstants.longestWorkoutWithKnownDurationInSeconds ? max(Int(length) / TimeConstants.secondsPerMinute, 1) : nil
        var compared = false
        improvements = workout.exercises.compactMap { log in
            guard
                let past = earlierWorkouts.lazy.compactMap({
                    $0.exercises.first { $0.exerciseID == log.exerciseID && $0.machineNumber == log.machineNumber }
                }).first,
                case let isHelp = catalog[log.exerciseID]?.load == .assistance,
                let before = past.bestSet(isHelp: isHelp), let after = log.bestSet(isHelp: isHelp)
            else { return nil }
            compared = true
            return after.isBetter(than: before, isHelp: isHelp)
                ? Improvement(exerciseID: log.exerciseID, before: before, after: after) : nil
        }
        hasComparison = compared
    }
}

extension ExerciseLog {
    func bestSet(isHelp: Bool) -> SetLog? { sets.max { $1.isBetter(than: $0, isHelp: isHelp) } }
}

extension SetLog {
    /// More weight is better, or less when the weight helps. With the same weight, more reps or seconds are.
    func isBetter(than other: SetLog, isHelp: Bool) -> Bool {
        guard let weightKg, let before = other.weightKg, weightKg != before else { return count > other.count }
        return isHelp ? weightKg < before : weightKg > before
    }
}

extension WorkoutLog {
    /// A set that was done, with its place in the list. The warm-up is number 0.
    struct DoneSet: Equatable, Identifiable, Sendable {
        let number: Int
        let log: SetLog
        var id: Int { number }
        var isWarmUp: Bool { number == 0 }
    }

    /// The sets of one exercise that were done. The warm-up is only in the record.
    func doneSets(of log: ExerciseLog) -> [DoneSet] {
        let item = record?.items.first { $0.exerciseID == log.exerciseID && $0.machine == log.machineNumber }
        let warmUp = item?.sets.first { $0.kind == .warmUp && $0.outcome == .done }.flatMap { set in
            set.count.map { SetLog(count: $0, weightKg: set.weightKg) }
        }
        return (warmUp.map { [DoneSet(number: 0, log: $0)] } ?? [])
            + log.sets.enumerated().map { DoneSet(number: $0.offset + 1, log: $0.element) }
    }
}
