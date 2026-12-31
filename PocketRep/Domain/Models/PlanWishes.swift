import Foundation

/// What the user wants from the plan. Protected areas and rules come before it.
struct PlanWishes: Codable, Hashable, Sendable {
    var leftOut: Set<Exercise.ID> = []
    var included: [Exercise.ID] = []
    var emphasis: MuscleGroup?
    /// Exercises chosen in spite of a protected area, to be done light and shallow. Nil in older plans.
    var careful: Set<Exercise.ID>?
}
