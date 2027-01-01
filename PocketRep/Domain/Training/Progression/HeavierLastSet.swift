/// When the last set gets heavier than the middle one. Our own judgement on top of Epley's estimate, not from a study.
struct HeavierLastSet: Sendable {
    let scheme: SetScheme
    /// How much heavier the last set would be than the middle one, and its repetitions.
    let stepShare: Double
    let reps: Int
    let isHelp: Bool

    /// - Parameters:
    ///   - results: of this exercise, newest first, without the easier workouts.
    ///   - nextWeightKg: of the middle set. The first workout with a new weight has no heavier set.
    func isEarned(by results: [ExerciseResult], nextWeightKg: Double) -> Bool {
        guard let latest = results.first, latest.weightKg == nextWeightKg, wentWell(latest) else { return false }
        if latest.saidLeft != nil || wasHeavier(latest) || wasHeavierBeforeTheRaise(results) { return true }
        // Nobody said how much was left, so once is not enough.
        return scheme.progression.areEnough(Array(results.prefix { $0.weightKg == nextWeightKg && wentWell($0) }))
    }

    /// It was heavier at the weight before, and has not been tried at this one yet.
    private func wasHeavierBeforeTheRaise(_ results: [ExerciseResult]) -> Bool {
        let row = results.prefix { $0.weightKg == results.first?.weightKg }
        guard let before = results.dropFirst(row.count).first, let old = before.weightKg, let new = row.first?.weightKg else {
            return false
        }
        return (isHelp ? new < old : new > old) && wasHeavier(before) && !row.contains(where: wasHeavier)
    }

    /// An answer has to leave enough by itself. Without one only the repetitions done count.
    private func wentWell(_ result: ExerciseResult) -> Bool {
        guard result.isReached, result.effort != .hard, let missed = result.missedInLast else { return false }
        // A last set that asked for less has to be done completely.
        guard missed <= 0 || (!result.lastAskedForLess && missed < scheme.progression.missedReps) else { return false }
        if let left = result.saidLeft, left < scheme.progression.fewestRepsInReserve { return false }
        return result.count + (result.saidLeft ?? 0) >= scheme.repsNeeded(for: reps, stepShare: stepShare)
    }

    private func wasHeavier(_ result: ExerciseResult) -> Bool {
        guard let middle = result.weightKg, let last = result.lastWeightKg else { return false }
        return isHelp ? last < middle : last > middle
    }
}

extension SetScheme.Progression {
    /// - Parameter results: good ones in a row at one weight, newest first.
    func areEnough(_ results: [ExerciseResult]) -> Bool {
        results.count >= workouts + (results.prefix(workouts).allSatisfy(\.isProvenByLast) ? 0 : moreWorkoutsWithoutProof)
    }
}
