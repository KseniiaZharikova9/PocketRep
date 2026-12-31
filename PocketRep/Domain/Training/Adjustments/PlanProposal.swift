import Foundation

struct PlanProposal: Equatable, Sendable {
    let changes: [PlanChange]
    let before: TrainingPlan
    let after: TrainingPlan
    let notes: [AdjustNote]
    /// Only for a change of the next workout.
    let next: Comparison?

    struct Comparison: Equatable, Sendable {
        let before: WorkoutFacts
        let after: WorkoutFacts
    }
}
