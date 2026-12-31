/// Puts the choices of a swap in an order. It never adds one, and plans do not use it.
protocol ExerciseRanking: Sendable {
    /// - Parameters:
    ///   - workout: all exercises of the same day.
    ///   - avoidSameMovement: the movement itself hurts.
    /// - Returns: what it knows of `allowed`, best first.
    func replacements(
        for exercise: Exercise.ID, in workout: [Exercise.ID], allowed: [Exercise.ID], person: UserProfile, avoidSameMovement: Bool
    ) -> [Exercise.ID]
}
