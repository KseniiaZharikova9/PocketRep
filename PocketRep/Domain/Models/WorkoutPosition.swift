import Foundation

/// Where a workout belongs: a block of weeks, a week in it, and a day of the plan. Never a weekday.
struct WorkoutPosition: Codable, Hashable, Sendable {
    let block: Int
    let week: Int
    let day: TrainingDay.ID
}
