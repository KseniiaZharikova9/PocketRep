/// What the deciding set of an exercise brought in one workout.
struct ExerciseResult: Sendable {
    let weightKg: Double?
    let count: Int
    /// Nil when it was not saved, as in the first versions.
    let planned: Int?
    let repsInReserveAnswer: RepsInReserveAnswer?
    /// The last set reached its repetitions.
    let reachedLast: Bool
    /// How many repetitions the last set fell short. Nil when it was not done.
    let missedInLast: Int?
    let lastWeightKg: Double?
    /// At the same weight, with fewer repetitions than the middle one.
    let lastAskedForLess: Bool
    /// The last set, with what was left, shows at least what the middle one asked for. Always so where it was not planned easier.
    let isProvenByLast: Bool
    let effort: Effort?

    /// Nil when the exercise was not done, or stopped before the set that decides.
    init?(of id: Exercise.ID, machine: Int, in workout: WorkoutLog) {
        effort = workout.effort
        let done = workout.record?.items.first { $0.exerciseID == id && $0.machine == machine && $0.hasRoles }
        if let done {
            guard let middle = done.done(.middle), let count = middle.count else { return nil }
            (weightKg, self.count, planned, repsInReserveAnswer) = (middle.weightKg, count, middle.plannedCount, middle.repsInReserveAnswer)
            let last = done.done(.last), missed = last.map { ($0.plannedCount ?? 0) - ($0.count ?? 0) }
            reachedLast = missed.map { $0 <= 0 } ?? false
            missedInLast = missed
            lastWeightKg = last?.weightKg
            let asked = middle.plannedCount ?? 0
            lastAskedForLess = last.map { $0.weightKg == middle.weightKg && ($0.plannedCount ?? asked) < asked } ?? false
            isProvenByLast = !lastAskedForLess || (last?.count ?? 0) + (Self.left(middle.repsInReserveAnswer, effort) ?? 0) >= asked
            return
        }
        // The same weight in every set. The weakest one counts, so the last weight is what the middle set is now.
        guard let log = workout.exercises.first(where: { $0.exerciseID == id && $0.machineNumber == machine }), let last = log.sets.last
        else { return nil }
        let item = workout.record?.items.first { $0.exerciseID == id && $0.machine == machine }
        weightKg = last.weightKg
        count = log.sets.map(\.count).min() ?? last.count
        planned = item?.sets.last { $0.kind == .working }?.plannedCount ?? item?.target?.lowerBound
        repsInReserveAnswer = item?.sets.last { $0.kind == .working && $0.outcome == .done }?.repsInReserveAnswer
        reachedLast = true
        missedInLast = 0
        lastWeightKg = last.weightKg
        lastAskedForLess = false
        isProvenByLast = true
    }

    var isReached: Bool { planned.map { count >= $0 } ?? true }
    var missed: Int { max((planned ?? count) - count, 0) }

    /// How many repetitions were left after the set: said, or felt in the whole workout. Nil when nobody said.
    var saidLeft: Int? { Self.left(repsInReserveAnswer, effort) }
    private static func left(_ answer: RepsInReserveAnswer?, _ effort: Effort?) -> Int? {
        answer?.rawValue ?? (effort == .easy ? repsInReserveAfterEasyWorkout : nil)
    }
    /// How many more repetitions than asked were possible: done or left.
    func left(above target: Int) -> Int { count - max(planned ?? target, target) + (saidLeft ?? 0) }
    private static let repsInReserveAfterEasyWorkout = 2
}

extension WorkoutRecord.Item {
    /// False for workouts from before every set had its own weight, and for exercises without one.
    var hasRoles: Bool { sets.contains { $0.role != nil } }

    func done(_ role: SetRole) -> WorkoutRecord.SetRecord? { sets.last { $0.role == role && $0.outcome == .done } }
}
