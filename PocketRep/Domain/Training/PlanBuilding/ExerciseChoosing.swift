/// Chooses the exercises of a new week. The days, the order, the sets, the weights and the limits stay with the rules.
protocol ExerciseChoosing: Sendable {
    /// - Parameter week: the muscles of each day, one for every place.
    /// - Returns: the exercises of each day. A place stays empty when nothing is left for it.
    func exercises(for week: [[MuscleGroup]], request: ExerciseRequest) throws(PlanError) -> [[Exercise]]
}

/// Whom the exercises are for, and what this person wants.
struct ExerciseRequest: Sendable {
    let profile: UserProfile
    var wishes = PlanWishes()
    /// Exercises of the last plan, used again where they fit.
    var known: Set<Exercise.ID> = []
    /// Used only when there is nothing else.
    var avoided: Set<Exercise.ID> = []

    /// A muscle is never dropped because the user dislikes every exercise for it.
    func withoutLeftOut(_ exercises: [Exercise]) -> [Exercise] {
        let liked = exercises.filter { !wishes.leftOut.contains($0.id) }
        return liked.isEmpty ? exercises : liked
    }
}
