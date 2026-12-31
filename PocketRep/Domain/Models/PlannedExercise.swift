import Foundation

struct PlannedExercise: Codable, Hashable, Identifiable, Sendable {
    var id: String { exerciseID }
    let exerciseID: Exercise.ID
    /// How many working sets. The warm-up set comes on top.
    var sets: Int
    /// Repetitions, or seconds when the exercise is timed.
    let target: ClosedRange<Int>
    var restSeconds: Int
    var repsInReserve: Int
    /// A weight the user said is fine, although it is above the estimate. It replaces the first guess.
    var confirmedLoadKg: Double?
}
