import Foundation

/// One value per level.
struct WeightByExperience: Decodable, Sendable {
    let beginner: Double
    let intermediate: Double
    let advanced: Double

    subscript(level: Experience) -> Double {
        switch level {
        case .beginner: beginner
        case .intermediate: intermediate
        case .advanced: advanced
        }
    }
    var all: [Double] { [beginner, intermediate, advanced] }
}

/// The first working weight of every loaded exercise, from StartingWeights.json.
struct StartingWeightTable: Decodable, Sendable {
    /// What the table needs to know. A missing answer leads to the more careful value.
    struct Person: Sendable {
        var sex: Sex?
        var experience: Experience?
        var age: Int?
        var bodyWeightKg: Double?
    }

    enum Basis: String, Decodable, Sendable { case derived, judgement }

    struct Row: Decodable, Sendable {
        let exercise: Exercise.ID
        let load: LoadType
        let male: WeightByExperience
        let female: WeightByExperience
        /// Nil for assistance, which is a share of body weight.
        let lowestResult: Double?
        let highestResult: Double?
        let basis: Basis
    }

    struct Source: Decodable, Sendable {
        let link: URL
        let licence: String
    }

    enum Issue: Error, Hashable, Sendable {
        case missing(Exercise.ID), unknown(Exercise.ID), archived(Exercise.ID), wrongLoad(Exercise.ID)
    }

    private struct BodyWeight: Decodable {
        let exponent: Double
        let least: Double
        let most: Double
    }

    private struct AgeBand: Decodable {
        let from: Int
        let factor: Double
        /// Added share of body weight for assistance.
        let moreHelp: Double
    }

    private struct Step: Decodable {
        let stepKg: Double
        let lightestKg: Double
        /// Heavier dumbbells come in larger steps.
        var largeFromKg: Double?
        var largeStepKg: Double?

        func size(at weight: Double) -> Double {
            guard let largeFromKg, let largeStepKg, weight > largeFromKg else { return stepKg }
            return largeStepKg
        }
    }

    private struct ReferenceKg: Decodable {
        let male: Double
        let female: Double
    }

    private enum CodingKeys: String, CodingKey { case referenceKg, bodyWeight, age, mostHelp, steps, weights, sources }
    /// Smaller than any weight, so 22.5 / 5 is a tie although the computer stores fractions roughly.
    private static let roundingTolerance = 1e-9

    let sources: [String: Source]
    private let rows: [Exercise.ID: Row]
    private let referenceKg: ReferenceKg
    private let bodyWeight: BodyWeight
    private let bands: [AgeBand]
    private let mostHelp: Double
    private let steps: [LoadType: Step]

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        referenceKg = try values.decode(ReferenceKg.self, forKey: .referenceKg)
        bodyWeight = try values.decode(BodyWeight.self, forKey: .bodyWeight)
        bands = try values.decode([AgeBand].self, forKey: .age).sorted { $0.from > $1.from }
        mostHelp = try values.decode(Double.self, forKey: .mostHelp)
        sources = try values.decode([String: Source].self, forKey: .sources)
        let named = try values.decode([String: Step].self, forKey: .steps)
        steps = Dictionary(uniqueKeysWithValues: named.compactMap { name, step in LoadType(rawValue: name).map { ($0, step) } })
        let list = try values.decode([Row].self, forKey: .weights)
        rows = Dictionary(list.map { ($0.exercise, $0) }) { first, _ in first }

        func refuse(_ key: CodingKeys, _ text: String) -> DecodingError {
            .dataCorruptedError(forKey: key, in: values, debugDescription: text)
        }
        guard referenceKg.male > 0, referenceKg.female > 0 else { throw refuse(.referenceKg, "Not above zero") }
        guard 0 < bodyWeight.least, bodyWeight.least <= 1, bodyWeight.most >= 1 else { throw refuse(.bodyWeight, "Limits out of range") }
        guard bands.allSatisfy({ 0 < $0.factor && $0.factor <= 1 && $0.moreHelp >= 0 }) else {
            throw refuse(.age, "Age must not raise a weight")
        }
        guard 0 < mostHelp, mostHelp <= 1 else { throw refuse(.mostHelp, "Share out of range") }
        guard rows.count == list.count else { throw refuse(.weights, "An exercise is there twice") }
        guard steps.values.allSatisfy({ $0.stepKg > 0 && $0.lightestKg >= 0 && ($0.largeStepKg ?? 1) > 0 }) else {
            throw refuse(.steps, "Step out of range")
        }
        for row in list {
            guard steps[row.load] != nil, row.isSound else { throw refuse(.weights, row.exercise) }
        }
    }

    func row(_ id: Exercise.ID) -> Row? { rows[id] }

    /// What does not fit the exercises of the app. A row for an archived exercise is harmless.
    func issues(in catalog: ExerciseCatalog) -> [Issue] {
        let missing = catalog.exercises.filter { $0.role != .archived && $0.usesWeight && rows[$0.id] == nil }.map { Issue.missing($0.id) }
        return missing
            + rows.values.sorted { $0.exercise < $1.exercise }.compactMap { row in
                guard let exercise = catalog[row.exercise] else { return .unknown(row.exercise) }
                if exercise.load != row.load { return .wrongLoad(row.exercise) }
                return exercise.role == .archived ? .archived(row.exercise) : nil
            }
    }

    /// The weight as the app saves it: the whole load, or the weight in one hand.
    /// - Parameters:
    ///   - stepKg: the step of the user's own machine, if it is known.
    ///   - isLowest: for an exercise that is chosen in spite of a protected area.
    func weight(for id: Exercise.ID, person: Person, stepKg: Double? = nil, isLowest: Bool = false) -> Double? {
        guard let row = rows[id], let step = steps[row.load] else { return nil }
        let value = (person.sex == .male ? row.male : row.female)[person.experience ?? .beginner]
        let reference = person.sex == .male ? referenceKg.male : referenceKg.female
        let band = person.age.flatMap { age in bands.first { age >= $0.from } }
        let sides = row.load.rules.entry == .perSide ? LoadRules.numberOfLoadedSides : 1
        let ownStep = stepKg.map { $0 / sides }
        guard row.load != .assistance else {
            return help(value + (band?.moreHelp ?? 0), of: person.bodyWeightKg ?? reference, step: ownStep ?? step.stepKg)
        }
        let lowest = max(row.lowestResult ?? 0, step.lightestKg)
        if isLowest { return lowest * sides }
        let size = person.bodyWeightKg.map { min(max(pow($0 / reference, bodyWeight.exponent), bodyWeight.least), bodyWeight.most) } ?? 1
        let exact = value * size * (band?.factor ?? 1)
        let grid = ownStep ?? step.size(at: exact)
        // To the nearest step, and to the lighter one when both are equally near.
        let nearest = (exact / grid - WeightSteps.halfOfOneStep - Self.roundingTolerance).rounded(.up) * grid
        return min(max(nearest, lowest), row.highestResult ?? nearest) * sides
    }

    /// More help is easier, so it is rounded up.
    private func help(_ share: Double, of bodyWeightKg: Double, step: Double) -> Double {
        let most = (bodyWeightKg * mostHelp / step + Self.roundingTolerance).rounded(.down) * step
        return min((bodyWeightKg * share / step - Self.roundingTolerance).rounded(.up) * step, most)
    }
}

private extension StartingWeightTable.Row {
    /// More experience never means less weight, and every value is inside its limits.
    var isSound: Bool {
        guard load != .bodyweight else { return false }
        guard load != .assistance else {
            return [male, female].allSatisfy { $0.all.allSatisfy { 0...1 ~= $0 } && $0.all == $0.all.sorted(by: >) }
        }
        guard let lowestResult, let highestResult, 0 <= lowestResult, lowestResult <= highestResult else { return false }
        return [male, female].allSatisfy {
            $0.all == $0.all.sorted() && $0.all.allSatisfy { value in value >= 0 && value <= highestResult }
        }
    }
}

extension StartingWeightTable.Person {
    init(_ profile: UserProfile) {
        self.init(sex: profile.sex, experience: profile.experience, age: profile.age, bodyWeightKg: profile.weightKg)
    }
}
