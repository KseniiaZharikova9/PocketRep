/// Choices of this app for easier workouts and for muscles that need rest.
enum BreakConstants {
    static let daysUntilAdjustmentExpires = 7
    static let workoutsAdjustedAfterIllness = 2
    static let workoutsAdjustedForOtherReasons = 1
    static let shareOfWeightWhenSore = 0.9
    /// More tired muscles than this make it the same kind of workout.
    static let tiredMusclesAcceptedInNextWorkout = 1
}
