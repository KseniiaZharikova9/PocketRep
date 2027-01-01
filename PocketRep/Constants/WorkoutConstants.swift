import Foundation

/// Choices of this app for a workout in progress and for its numbers.
enum WorkoutConstants {
    // MARK: Time

    static let restExtensionInSeconds = 30
    static let restAfterWarmUpInSeconds = 45
    /// Later the user is back in the app anyway, and a sound would only surprise.
    static let secondsInWhichTheRestSoundIsUseful: TimeInterval = 2
    static let estimatedSecondsPerSet = 40
    static let estimatedSecondsToChangeExercise = 60
    /// A workout resumed much later has no meaningful length.
    static let longestWorkoutWithKnownDurationInSeconds: TimeInterval = 4 * TimeConstants.secondsPerHour

    static let secondsTheFinishedWorkoutStaysOnTheLockScreen: TimeInterval = 5 * 60

    // MARK: What can be entered

    static let allowedRepsOrSecondsPerSet = 1...300
    static let heaviestWeightThatCanBeEnteredInKg = 500.0
    static let secondsChangedPerTap = 5

    // MARK: Weights

    /// Smaller than any weight, because the computer stores fractions roughly.
    static let roundingToleranceForWeightsInKg = 1e-6
}
