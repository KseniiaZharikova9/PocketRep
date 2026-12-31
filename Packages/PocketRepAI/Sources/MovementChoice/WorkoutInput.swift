/// A workout that still has places to fill: the one question the model answers, for a new plan and for a swap.
public struct WorkoutInput: Sendable, Hashable {
    public let person: TrainedPerson
    /// What the workout has already.
    public let movements: Set<String>
    /// How many more exercises every muscle gets.
    public let placesLeft: [String: Int]

    public init(person: TrainedPerson, movements: Set<String>, placesLeft: [String: Int]) {
        self.person = person
        self.movements = movements
        self.placesLeft = placesLeft
    }
}
