/// Turns an exercise into sets, reps and rest.
struct SetsAndRepsRules: Sendable {
    let rules: TrainingRules

    func prescribe(_ exercise: Exercise, profile: UserProfile) -> PlannedExercise {
        let setsAndReps = setsAndReps(for: exercise, profile: profile)
        return PlannedExercise(
            exerciseID: exercise.id,
            sets: rules.scheme.workingSets,
            target: exercise.isTimed ? PlanConstants.plannedHoldInSeconds : setsAndReps.reps,
            restSeconds: setsAndReps.restSeconds,
            repsInReserve: rules.effort.minimumReserve(for: profile),
            confirmedLoadKg: rules.selector.isBarTooHeavy(exercise, for: profile)
                ? exercise.load.rules(in: profile.weightUnit).emptyBarKg : nil
        )
    }

    private func setsAndReps(for exercise: Exercise, profile: UserProfile) -> GoalRules.SetsAndReps {
        let goal = profile.goal.rules
        guard let heavy = goal.heavyBarbell, exercise.load == .barbell, !exercise.muscle.isSmall, profile.experience > .beginner
        else { return goal.standard }
        return heavy
    }

    /// In their first weeks new lifters learn the movements, without extra work for one muscle.
    func isStarting(_ profile: UserProfile, stage: Int) -> Bool {
        profile.experience == .beginner
            && stage * PlanConstants.weeksInTrainingBlock <= rules.numbers.weeksInWhichBeginnersLearnTheMovements
    }
}
