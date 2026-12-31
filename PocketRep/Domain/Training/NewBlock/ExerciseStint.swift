import Foundation

/// One exercise on its present machine, for as long as it has been in every block without a gap.
struct ExerciseStint: Sendable {
    struct Result: Equatable, Sendable {
        let date: Date
        let block: Int
        let weightKg: Double?
        /// With help of a machine: the body without the help. Zero without any weight.
        let liftedKg: Double
        /// Of the set that decides, or seconds.
        let reps: Int

        func isBetter(than other: Result) -> Bool {
            let more = liftedKg - other.liftedKg
            return abs(more) > WorkoutConstants.roundingToleranceForWeightsInKg ? more > 0 : reps > other.reps
        }
    }

    /// Newest first, without easier workouts, since the last break or lighter start.
    let results: [Result]
    /// Blocks in a row with this exercise, up to the last one.
    let blocks: Int
    /// What the machine or the weight showed last.
    let lastWeightKg: Double?

    /// The first of the best ones.
    var best: Result? { results.reversed().reduce(nil) { best, next in best.map { next.isBetter(than: $0) ? next : $0 } ?? next } }
}

/// Reads the log once for all exercises of a plan.
struct TrainingLogReader: Sendable {
    private let plan: TrainingPlan
    private let history: [WorkoutLog]
    private let blockRules: BlockRules
    /// Newest first.
    private let blocks: [Int]
    private let workoutsSinceBreak: Int
    private let dayCounter: any DayCounting

    /// - Parameter breakDays: so many days without any workout are a break.
    init(plan: TrainingPlan, history: [WorkoutLog], breakDays: Int, blockRules: BlockRules, dayCounter: any DayCounting, now: Date) {
        self.plan = plan
        self.history = history
        self.blockRules = blockRules
        self.dayCounter = dayCounter
        blocks = history.reduce(into: []) { if $0.last != $1.position.block { $0.append($1.position.block) } }
        workoutsSinceBreak =
            BreakRules.workoutsSinceBreak(ofDays: breakDays, plan: plan, history: history, dayCounter: dayCounter, now: now)
            ?? history.count
    }

    func days(from start: Date, to end: Date) -> Int { dayCounter.days(from: start, to: end) }

    func stint(of exercise: Exercise) -> ExerciseStint {
        let machine = plan.machine(for: exercise.id).current
        let used = Set(history.lazy.filter { $0.exercises.contains { $0.exerciseID == exercise.id } }.map(\.position.block))
        let inRow = Array(blocks.prefix(while: used.contains))
        let lighterStart = plan.blockAnswers.lighterStarts[exercise.id].flatMap { $0.machine == machine ? $0.date : nil } ?? .distantPast
        var results: [ExerciseStint.Result] = [], lastWeight: Double?
        for (index, workout) in history.enumerated() where inRow.contains(workout.position.block) && !blockRules.isEasy(workout) {
            guard let result = result(of: exercise, machine: machine, in: workout) else { continue }
            if lastWeight == nil { lastWeight = result.weightKg }
            if index < workoutsSinceBreak, workout.finishedAt >= lighterStart { results.append(result) }
        }
        return ExerciseStint(results: results, blocks: inRow.count, lastWeightKg: lastWeight)
    }

    private func result(of exercise: Exercise, machine: Int, in workout: WorkoutLog) -> ExerciseStint.Result? {
        guard let result = ExerciseResult(of: exercise.id, machine: machine, in: workout) else { return nil }
        let bodyWeight = workout.record?.bodyWeightKg ?? plan.profile.weightKg, weight = result.weightKg ?? 0
        return ExerciseStint.Result(
            date: workout.finishedAt, block: workout.position.block, weightKg: result.weightKg,
            liftedKg: exercise.load == .assistance ? bodyWeight - weight : weight, reps: result.count)
    }

    /// The exercises done in the last blocks.
    func used(inLastBlocks count: Int) -> Set<Exercise.ID> {
        let last = Set(blocks.prefix(count))
        return Set(history.lazy.filter { last.contains($0.position.block) }.flatMap(\.exercises).map(\.exerciseID))
    }
}
