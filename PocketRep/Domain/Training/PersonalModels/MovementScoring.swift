/// The name of a movement in the trained model, finer than `MovementPattern`: a leg press is not a squat.
typealias MovementName = String

/// How well movements fit into a workout, learned from training programmes. It never says what is allowed.
protocol MovementScoring: Sendable {
    /// Reads the model once. Without it there are no scores.
    func load() async
    /// Nil for an exercise the model does not know.
    func movement(of exercise: Exercise.ID) -> MovementName?
    /// Higher is better. Only the scores of one call can be compared.
    /// - Parameters:
    ///   - movements: what the workout has already.
    ///   - placesLeft: how many more exercises every muscle gets in this workout.
    /// - Returns: nil while there is no model.
    func scores(for person: UserProfile, movements: Set<MovementName>, placesLeft: [MuscleGroup: Int]) -> [MovementName: Double]?
}
