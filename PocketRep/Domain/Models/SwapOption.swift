import Foundation

struct SwapOption: Identifiable, Sendable {
    let exercise: Exercise
    /// The user has to say first that it is possible.
    let needsConfirmation: Bool
    var id: Exercise.ID { exercise.id }
}
