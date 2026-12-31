/// The trained numbers, as they are in the file.
struct MovementModel: Decodable {
    struct Exercise: Decodable {
        let movement: String
        let priority: Int
        let isSecondary: Bool

        private enum CodingKeys: String, CodingKey {
            case movement, priority
            case isSecondary = "secondary"
        }
    }

    let movements: [String]
    let personFacts: [String]
    let muscles: [String]
    /// How often the studies used a movement.
    let popularity: [String: Double]
    let exercises: [String: Exercise]
    let muscleOfMovement: [String: String]
    let networks: [MovementNetwork]

    private enum CodingKeys: String, CodingKey {
        case movements, muscles, popularity, exercises
        case personFacts = "context"
        case muscleOfMovement = "muscleOf"
        case networks = "nets"
    }

    var inputCount: Int { movements.count + personFacts.count + muscles.count }
    var isComplete: Bool { !networks.isEmpty && networks.allSatisfy { $0.fits(inputCount: inputCount, outputCount: movements.count) } }
}
