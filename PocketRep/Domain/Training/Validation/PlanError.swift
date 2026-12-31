enum PlanError: Error, Equatable {
    case profileOutOfRange
    case noSafeExercise(MuscleGroup)
    case unsafePlan([PlanIssue])
    /// The plan source failed for a reason that is not about the profile.
    case generationFailed
}
