import Foundation

/// What the next workout asks for, to compare before and after.
struct WorkoutFacts: Equatable, Sendable {
    let minutes: Int
    let sets: Int
    let exercises: [Exercise.ID]
    /// The middle set.
    let targets: [Exercise.ID: SetLog]
    let rows: [Exercise.ID: [PlannedSet]]
    let restSeconds: [Exercise.ID: Int]
    /// The top of the planned range.
    let most: [Exercise.ID: Int]
}
