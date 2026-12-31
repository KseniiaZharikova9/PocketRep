/// An allowed exercise with its movement in the model.
struct ExerciseOption: Sendable {
    let exercise: Exercise
    let movement: MovementName
    /// Lighter exercises are main ones only where nothing else is allowed.
    let isMain: Bool
    /// In the order of the rules.
    let place: Int
}
