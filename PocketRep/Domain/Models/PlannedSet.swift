/// A light set to get ready, or one that counts.
enum SetKind: String, Codable, Sendable { case warmUp, working }

/// The place of a working set in its exercise. Nil in exercises without a weight and in workouts from before every set had its own.
enum SetRole: String, Codable, Sendable {
    case first
    /// Decides how the weight goes on.
    case middle
    case last
}

/// One row of an exercise: what to lift and how often.
struct PlannedSet: Codable, Hashable, Sendable {
    let kind: SetKind
    var role: SetRole?
    /// Repetitions, or seconds when the exercise is timed.
    let count: Int
    /// Nil without a weight.
    var weightKg: Double?
}

/// How the working sets of an exercise relate to each other.
enum SetMode: Sendable {
    /// The last set stays at the weight of the middle one.
    case hold
    /// The last set is the heaviest.
    case rising
    /// Every set a step lighter.
    case easier
}
