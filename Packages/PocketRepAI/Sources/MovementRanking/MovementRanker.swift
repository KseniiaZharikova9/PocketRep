import Foundation

/// Puts exercises the rules already allow in an order, by what training programmes in open research articles combine.
/// It never adds an exercise and does not build a plan.
public struct MovementRanker: Sendable {
    private enum AgeGroup {
        static let firstAgeOfOlder = 60
        static let firstAgeOfMiddle = 35
    }

    /// The names of the inputs in the file.
    private enum PersonFact {
        static let trained = "level trained"
        static let untrained = "level untrained"
        static let sexPrefix = "sex "
        static let older = "age 60+"
        static let younger = "age <35"
    }

    private enum ModelFile {
        static let name = "MovementModel"
        static let fileExtension = "json"
    }

    private let model: MovementModel
    private let positionOfMovement: [String: Int]

    /// The model that comes with the package.
    public init() throws(MovementModelError) {
        guard let file = Bundle.module.url(forResource: ModelFile.name, withExtension: ModelFile.fileExtension) else {
            throw .fileIsMissing
        }
        guard let data = try? Data(contentsOf: file) else { throw .fileIsUnreadable }
        try self.init(data: data)
    }

    init(data: Data) throws(MovementModelError) {
        guard let model = try? JSONDecoder().decode(MovementModel.self, from: data) else { throw .fileIsUnreadable }
        guard model.isComplete else { throw .sizesDoNotMatch }
        self.model = model
        positionOfMovement = Dictionary(
            uniqueKeysWithValues: model.movements.enumerated().map { position, movement in (movement, position) })
    }

    /// The allowed exercises that can take the place of another one, best first.
    /// - Parameters:
    ///   - workout: all exercises of the same day.
    ///   - avoidSameMovement: the movement itself is the problem, so another one is wanted.
    /// - Returns: nothing that is not in `allowed`. Empty when the exercise is not known.
    public func replacements(
        for exercise: String, in workout: [String], allowed: [String], person: RankingPerson, avoidSameMovement: Bool = false
    ) -> [String] {
        guard let replaced = model.exercises[exercise], let muscle = model.muscleOfMovement[replaced.movement] else { return [] }
        let otherMovements = Set(workout.filter { $0 != exercise }.compactMap { model.exercises[$0]?.movement })
        let scores = scores(besides: otherMovements, muscle: muscle, person: person)
        let candidates = allowed.filter { id in
            guard let candidate = model.exercises[id], id != exercise, !workout.contains(id) else { return false }
            return model.muscleOfMovement[candidate.movement] == muscle && !(avoidSameMovement && candidate.movement == replaced.movement)
        }
        return sorted(candidates, alreadyTrained: otherMovements) { scores[$0] ?? -.infinity }
    }

    /// The allowed exercises, the movements that studies used most first.
    func sortedByPopularity(_ allowed: [String]) -> [String] {
        sorted(allowed, alreadyTrained: []) { model.popularity[$0] ?? 0 }
    }

    /// Movements the day does not have yet come first and lighter variants last. Then the score counts, then the order of the catalog.
    private func sorted(_ ids: [String], alreadyTrained: Set<String>, score: (String) -> Double) -> [String] {
        let known = Set(ids).compactMap { id in model.exercises[id].map { (id: id, exercise: $0, score: score($0.movement)) } }
        return known.sorted { first, second in
            if first.exercise.isSecondary != second.exercise.isSecondary { return !first.exercise.isSecondary }
            let isFirstTrained = alreadyTrained.contains(first.exercise.movement),
                isSecondTrained = alreadyTrained.contains(second.exercise.movement)
            if isFirstTrained != isSecondTrained { return !isFirstTrained }
            if first.score != second.score { return first.score > second.score }
            if first.exercise.priority != second.exercise.priority { return first.exercise.priority < second.exercise.priority }
            return first.id < second.id
        }.map(\.id)
    }

    private func scores(besides movements: Set<String>, muscle: String, person: RankingPerson) -> [String: Double] {
        let inputs = inputs(besides: movements, muscle: muscle, person: person)
        let start = Array(repeating: 0.0, count: model.movements.count)
        let total = model.networks.reduce(start) { total, network in zip(total, network.logarithmicShares(for: inputs)).map { $0 + $1 } }
        return Dictionary(uniqueKeysWithValues: zip(model.movements, total))
    }

    /// One for everything that is true, zero for the rest: first the movements of the day, then the person, then the muscle.
    private func inputs(besides movements: Set<String>, muscle: String, person: RankingPerson) -> [Double] {
        var inputs = Array(repeating: 0.0, count: model.inputCount)
        for position in movements.compactMap({ positionOfMovement[$0] }) { inputs[position] = 1 }
        let facts = facts(about: person), firstFact = model.movements.count, firstMuscle = firstFact + model.personFacts.count
        for (offset, name) in model.personFacts.enumerated() where facts.contains(name) { inputs[firstFact + offset] = 1 }
        if let offset = model.muscles.firstIndex(of: muscle) { inputs[firstMuscle + offset] = 1 }
        return inputs
    }

    private func facts(about person: RankingPerson) -> Set<String> {
        var facts: Set<String> = [person.isTrained ? PersonFact.trained : PersonFact.untrained]
        if let sex = person.sex { facts.insert(PersonFact.sexPrefix + sex.rawValue) }
        if person.age >= AgeGroup.firstAgeOfOlder { facts.insert(PersonFact.older) }
        if person.age < AgeGroup.firstAgeOfMiddle { facts.insert(PersonFact.younger) }
        return facts
    }
}
