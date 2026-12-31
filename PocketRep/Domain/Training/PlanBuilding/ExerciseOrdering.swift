/// Orders exercises the rules already allow for one muscle. It never adds or removes one.
protocol ExerciseOrdering: Sendable {
    /// - Parameter allowed: in the order of the catalog.
    func ordered(_ allowed: [Exercise], for profile: UserProfile) -> [Exercise]
}
