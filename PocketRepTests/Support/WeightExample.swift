import Foundation
import Testing
@testable import PocketRep

/// People and the exact first weights they get, from starting-weights.json.
struct WeightExample: Decodable, CustomTestStringConvertible, Sendable {
    struct Person: Decodable, Sendable {
        let sex: Sex, experience: String, age: Int, bodyWeightKg: Double
    }

    let name: String, person: Person, weightsKg: [Exercise.ID: Double]

    var testDescription: String { name }

    static func all() throws -> [WeightExample] { try JSONDecoder().decode([WeightExample].self, from: Fixture.data("starting-weights")) }

    func tablePerson() throws -> StartingWeightTable.Person {
        let experience = try #require(Experience.allCases.first { "\($0)" == person.experience })
        return StartingWeightTable.Person(sex: person.sex, experience: experience, age: person.age, bodyWeightKg: person.bodyWeightKg)
    }
}

/// Files that belong to the tests.
enum Fixture {
    private final class Token {}

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: #require(Bundle(for: Token.self).url(forResource: name, withExtension: "json")))
    }
}
