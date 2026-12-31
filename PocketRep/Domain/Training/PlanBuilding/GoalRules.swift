/// The training numbers that belong to each profile choice.
/// A new goal gets all of its numbers here.
struct GoalRules: Sendable {
    struct SetsAndReps: Sendable {
        let reps: ClosedRange<Int>
        let restSeconds: Int
    }

    let standard: SetsAndReps
    /// Used for barbell lifts once the user is past the beginner level. Nil if the goal has no heavy work.
    let heavyBarbell: SetsAndReps?

    static let technique = GoalRules(standard: SetsAndReps(reps: 8...12, restSeconds: 75), heavyBarbell: nil)
    static let strength = GoalRules(
        standard: SetsAndReps(reps: 6...10, restSeconds: 90), heavyBarbell: SetsAndReps(reps: 4...6, restSeconds: 180))
    static let muscle = GoalRules(standard: SetsAndReps(reps: 8...12, restSeconds: 90), heavyBarbell: nil)
}

extension Goal {
    var rules: GoalRules {
        switch self {
        case .technique: .technique
        case .strength: .strength
        case .muscle: .muscle
        }
    }
}
