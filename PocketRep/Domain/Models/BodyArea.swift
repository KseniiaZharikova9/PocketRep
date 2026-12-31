enum BodyArea: String, Codable, CaseIterable, Sendable {
    case legs, upperBody

    var muscles: Set<MuscleGroup> {
        switch self {
        case .legs: [.quads, .posteriorChain, .calves, .adductors]
        case .upperBody: [.chest, .back, .shoulders, .arms]
        }
    }
}
