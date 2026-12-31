import Foundation

/// Says how well each movement fits into a workout, by what training programmes in open research articles combine.
/// It knows no rules: what is allowed and what a week needs is decided by the app.
public struct MovementModel: Sendable {
    private enum AgeGroup {
        static let firstAgeOfOlder = 60
        static let firstAgeOfMiddle = 35
    }

    /// The names of the inputs in the file.
    private enum PersonFact {
        static let trained = "level trained"
        static let untrained = "level untrained"
        static let sexPrefix = "sex "
        static let younger = "age <35"
        static let middle = "age 35-59"
        static let older = "age 60+"
    }

    private enum ModelFile {
        static let name = "PlanModel"
        static let fileExtension = "json"
    }

    /// The model was trained with the number of places divided by this.
    private static let placesOfFullWorkout = 6.0

    private let file: MovementModelFile

    /// The model that comes with the package.
    public init() throws(MovementModelError) {
        guard let url = Bundle.module.url(forResource: ModelFile.name, withExtension: ModelFile.fileExtension) else {
            throw .fileIsMissing
        }
        guard let data = try? Data(contentsOf: url) else { throw .fileIsUnreadable }
        try self.init(data: data)
    }

    public init(data: Data) throws(MovementModelError) {
        guard let file = try? JSONDecoder().decode(MovementModelFile.self, from: data) else { throw .fileIsUnreadable }
        guard file.isComplete else { throw .sizesDoNotMatch }
        self.file = file
    }

    /// Nil for an exercise the model does not know.
    public func movement(of exercise: String) -> String? { file.exercises[exercise]?.movement }

    /// A score for every movement, higher is better. Only the scores of one input can be compared.
    public func scores(for input: WorkoutInput) -> [String: Double] {
        let inputs = numbers(for: input)
        let start = Array(repeating: 0.0, count: file.movements.count)
        let total = file.networks.reduce(start) { total, network in zip(total, network.logarithmicShares(for: inputs)).map(+) }
        return Dictionary(uniqueKeysWithValues: zip(file.movements, total.map { $0 / Double(file.networks.count) }))
    }

    /// The order the model was trained with: movements, person, places of every muscle, all places, places are known.
    private func numbers(for input: WorkoutInput) -> [Double] {
        let facts = facts(about: input.person)
        let placesLeft = file.muscles.map { Double(input.placesLeft[$0, default: 0]) }
        return file.movements.map { input.movements.contains($0) ? 1 : 0 } + file.personFacts.map { facts.contains($0) ? 1 : 0 }
            + placesLeft + [placesLeft.reduce(0, +) / Self.placesOfFullWorkout, 1]
    }

    private func facts(about person: TrainedPerson) -> Set<String> {
        var facts: Set<String> = []
        if let isTrained = person.isTrained { facts.insert(isTrained ? PersonFact.trained : PersonFact.untrained) }
        if let sex = person.sex { facts.insert(PersonFact.sexPrefix + sex.rawValue) }
        switch person.age {
        case nil: break
        case .some(..<AgeGroup.firstAgeOfMiddle): facts.insert(PersonFact.younger)
        case .some(..<AgeGroup.firstAgeOfOlder): facts.insert(PersonFact.middle)
        case .some: facts.insert(PersonFact.older)
        }
        return facts
    }
}
