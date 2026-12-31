/// Orders exercises the rules already allow for one muscle. It never adds or removes one.
/// Main exercises first. The secondary ones follow for a protected area or the user's own choice.
struct CatalogExerciseOrdering: Sendable {
    /// - Parameter allowed: in the order of the catalog.
    func ordered(_ allowed: [Exercise], for profile: UserProfile) -> [Exercise] {
        func rank(_ exercise: Exercise) -> [Int] {
            [
                exercise.role == .main ? 0 : 1, exercise.pattern.movement.rawValue,
                -exercise.equipment.planningPriority(for: profile.experience).rawValue, -exercise.level.rawValue,
                exercise.hasClip ? 0 : 1,
            ]
        }
        // An exercise the app can show comes before an equal one it cannot. Then the order of the catalog decides between equals.
        return allowed.enumerated().sorted { lhs, rhs in
            (rank(lhs.element) + [lhs.offset]).lexicographicallyPrecedes(rank(rhs.element) + [rhs.offset])
        }.map(\.element)
    }
}
