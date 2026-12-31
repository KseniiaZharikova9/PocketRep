/// Choices of this app for every plan. Numbers from the training sources are in the JSON files instead.
enum PlanConstants {
    // MARK: The block

    /// Athletes in a survey planned a lighter period every 5.6 weeks on average, for about 6 days, mostly with
    /// fewer sets (Rogerson et al., Sports Medicine - Open, 2024). Six weeks and lighter weights instead of fewer sets are this app's choice.
    static let weeksInTrainingBlock = 6
    static let lighterWeekOfBlock = 6

    // MARK: The week

    static let allowedSetsPerMusclePerWeek = 4...20
    static let timesPerWeekEachMuscleShouldBeTrained = 2
    /// Our own judgement: where there is a choice, one exercise is not in more workouts of a week than this.
    static let workoutsPerWeekWithSameExercise = 2
    static let fewestDaysForUpperLowerSplit = 4
    static let daysOfUpperLowerSplitWithoutFullBodyDay = 4

    // MARK: The workout

    /// Our own judgement, not from a study: one more exercise for a muscle does not make the exercises of a workout longer than this.
    static let longestWorkoutWithoutWalksInMinutes = 65
    /// Our own judgement, not from a study: a workout that takes longer with both walks loses its last small exercise.
    static let longestWorkoutWithWalksInMinutes = 80
    static let timeLimitChoicesInMinutes = [20, 30, 45]
    static let exerciseChoicesPerMuscle = 4
    static let plannedHoldInSeconds = 20...40

    // MARK: What the check of a finished plan accepts

    static let allowedSetsPerExercise = 1...5
    static let allowedRepsPerSet = 3...20
    static let allowedHoldInSeconds = 10...60
    static let allowedRestInSeconds = 30...300

    // MARK: Changes

    /// Our own judgement: about half a year. Weights with help and first weights depend on the body weight.
    static let daysUntilBodyWeightIsOld = 180
    static let numberOfImprovementsToShowAtNewBlock = 3

    static let numberOfPlanChangesToKeep = 20
    static let numberOfPlanChangesToShow = 5
    static let numberOfWeightChangesToShow = 4
    /// Goes up when saved plans have to get their sets anew.
    static let currentVersionOfSetRules = 3
}
