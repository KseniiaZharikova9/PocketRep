import Foundation

/// A decision about the training, with its date. IDs and numbers only, and it stays on the device.
struct TrainingEvent: Codable, Hashable, Sendable {
    enum Outcome: String, Codable, Sendable {
        case applied, cancelled
        /// The answer needed no change, or none was safe.
        case unchanged
    }

    enum Kind: Codable, Hashable, Sendable {
        case swapped(from: Exercise.ID, to: Exercise.ID, day: TrainingDay.ID)
        case planChanged([PlanChange])
        case adjusted(AdjustOption, Outcome)
        case changeUndone([PlanChange])
        case blockStarted(Int)
        case breakAnswered(trained: Bool, isLong: Bool)
        case lighterWeekSkipped(Bool)
        case workoutDiscarded(WorkoutPosition)
        case workoutDeleted(finishedAt: Date)
    }

    let date: Date
    let kind: Kind
}
