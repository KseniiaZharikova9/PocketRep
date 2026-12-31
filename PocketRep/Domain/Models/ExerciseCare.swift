import Foundation

/// Another way to do an exercise for people who protect an area.
struct ExerciseCare: Decodable, Sendable {
    let areas: Set<Limitation>
    /// The step of the technique it replaces.
    let step: Int
    let sources: [URL]
}
