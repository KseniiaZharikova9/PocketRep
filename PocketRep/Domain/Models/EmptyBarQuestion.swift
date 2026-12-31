import Foundation

struct EmptyBarQuestion: Identifiable, Sendable {
    let exercise: Exercise
    /// The logged dumbbell results are strong enough. Otherwise the question comes from the user's experience.
    let isEarned: Bool
    var id: Exercise.ID { exercise.id }
}
