/// Checks any plan before the user sees it, whether rules or a model produced it.
struct PlanValidator: Sendable {
    private let rules: TrainingRules

    init(rules: TrainingRules) { self.rules = rules }

    func issues(in schedule: WeekSchedule, for profile: UserProfile, confirmed: Set<Exercise.ID> = []) -> [PlanIssue] {
        let dayCount: [PlanIssue] = schedule.days.count == profile.daysPerWeek ? [] : [.wrongDayCount]
        return dayCount
            + schedule.days.flatMap { issues(in: $0, for: profile, confirmed) }
            + MuscleGroup.main.flatMap { weeklyIssues(for: $0, in: schedule) }
    }

    private func issues(in day: TrainingDay, for profile: UserProfile, _ confirmed: Set<Exercise.ID>) -> [PlanIssue] {
        var issues: [PlanIssue] = []
        var seen: Set<Exercise.ID> = []
        for item in day.exercises {
            guard let exercise = rules.catalog[item.exerciseID] else {
                issues.append(.unknownExercise(item.exerciseID))
                continue
            }
            if !seen.insert(item.exerciseID).inserted { issues.append(.duplicateExercise(item.exerciseID)) }
            if !rules.selector.isAllowed(exercise, for: profile, confirmed: confirmed) { issues.append(.notAllowed(item.exerciseID)) }
            if !isDoseInRange(item, isTimed: exercise.isTimed) { issues.append(.doseOutOfRange(item.exerciseID)) }
            if item.repsInReserve < rules.effort.minimumReserve(for: profile) {
                issues.append(.tooCloseToFailure(item.exerciseID))
            }
        }
        return issues
    }

    private func isDoseInRange(_ item: PlannedExercise, isTimed: Bool) -> Bool {
        let targets = isTimed ? PlanConstants.allowedHoldInSeconds : PlanConstants.allowedRepsPerSet
        return PlanConstants.allowedSetsPerExercise.contains(item.sets)
            && targets.contains(item.target.lowerBound)
            && targets.contains(item.target.upperBound)
            && PlanConstants.allowedRestInSeconds.contains(item.restSeconds)
    }

    private func weeklyIssues(for muscle: MuscleGroup, in schedule: WeekSchedule) -> [PlanIssue] {
        var issues: [PlanIssue] = []
        if schedule.weeklyWorkouts(for: muscle, in: rules.catalog) < PlanConstants.timesPerWeekEachMuscleShouldBeTrained {
            issues.append(.trainedTooRarely(muscle))
        }
        if !PlanConstants.allowedSetsPerMusclePerWeek.contains(schedule.weeklySets(for: muscle, in: rules.catalog)) {
            issues.append(.weeklyVolumeOutOfRange(muscle))
        }
        return issues
    }
}
