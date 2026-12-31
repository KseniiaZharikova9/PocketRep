/// The trained numbers, as they are in the file.
struct MovementModelFile: Decodable {
    struct Exercise: Decodable {
        let movement: String
    }

    let movements: [String]
    let personFacts: [String]
    let muscles: [String]
    let exercises: [String: Exercise]
    let networks: [MovementNetwork]

    private enum CodingKeys: String, CodingKey {
        case movements, muscles, exercises
        case personFacts = "context"
        case networks = "nets"
    }

    /// After the movements, the person and the muscles come two numbers more: all places left, and that the places are known.
    private static let numbersAboutAllPlaces = 2

    var inputCount: Int { movements.count + personFacts.count + muscles.count + Self.numbersAboutAllPlaces }

    var isComplete: Bool {
        let known = Set(movements)
        return !networks.isEmpty && known.count == movements.count && exercises.values.allSatisfy { known.contains($0.movement) }
            && networks.allSatisfy { $0.fits(inputCount: inputCount, outputCount: movements.count) }
    }
}
