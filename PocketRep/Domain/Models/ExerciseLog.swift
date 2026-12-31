import Foundation

/// One finished set. The count is repetitions, or seconds when the exercise is timed.
struct SetLog: Codable, Hashable, Sendable {
    var count: Int
    var weightKg: Double?
}

struct ExerciseLog: Codable, Hashable, Sendable {
    let exerciseID: Exercise.ID
    var sets: [SetLog]
    /// Nil means the first machine, also in logs from before machines were told apart.
    var machine: Int?
    var machineNumber: Int { machine ?? 1 }
}
