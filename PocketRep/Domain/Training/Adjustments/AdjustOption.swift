import Foundation

/// A ready answer the user can tap. Rules decide what it changes and by how much.
enum AdjustOption: Codable, Hashable, Sendable {
    case shorter(minutes: Int)
    case sore(BodyArea)
    case tired, stillIll, recovered, tooEasy, tooHard
    case hurts(Limitation)
    case swap(Exercise.ID, with: Exercise.ID)
    case focus(MuscleGroup)
    /// For an exercise without another one for the same muscle.
    case skip(Exercise.ID), lighten(Exercise.ID)

}
