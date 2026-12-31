enum PlanIssue: Hashable, Sendable {
    case wrongDayCount
    case unknownExercise(String)
    case duplicateExercise(String)
    case notAllowed(String)
    case doseOutOfRange(String)
    case tooCloseToFailure(String)
    case trainedTooRarely(MuscleGroup)
    case weeklyVolumeOutOfRange(MuscleGroup)
}
