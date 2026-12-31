import Foundation
@testable import MovementRanking
import Testing

struct MovementRankerTests {
    /// A question with the answer of a separate version written with numpy.
    private struct ReferenceRanking: Decodable {
        let exercise: String
        let workout: [String]
        let allowed: [String]
        let sex: String?
        let age: Int
        let isTrained: Bool
        let avoidsSameMovement: Bool
        let expected: [String]

        private enum CodingKeys: String, CodingKey {
            case exercise, allowed, sex, age, expected
            case workout = "session", isTrained = "trained", avoidsSameMovement = "avoid"
        }

        var person: RankingPerson { RankingPerson(sex: sex.flatMap(RankingPerson.Sex.init), age: age, isTrained: isTrained) }
    }

    private static let referenceCount = 60
    private let ranker: MovementRanker

    init() throws { ranker = try MovementRanker() }

    @Test func theOrderMatchesTheReference() throws {
        let file = try #require(Bundle.module.url(forResource: "ReferenceRankings", withExtension: "json"))
        let references = try JSONDecoder().decode([ReferenceRanking].self, from: Data(contentsOf: file))
        #expect(references.count == Self.referenceCount)
        for reference in references {
            let order = ranker.replacements(
                for: reference.exercise, in: reference.workout, allowed: reference.allowed, person: reference.person,
                avoidSameMovement: reference.avoidsSameMovement)
            #expect(order == reference.expected)
        }
    }

    @Test func anUnknownExerciseOrNoChoiceGivesNothing() {
        let person = RankingPerson(sex: nil, age: 40, isTrained: false)
        #expect(ranker.replacements(for: "unknown", in: [], allowed: ["leg-press"], person: person).isEmpty)
        #expect(ranker.replacements(for: "leg-press", in: ["leg-press"], allowed: [], person: person).isEmpty)
    }

    @Test func aBrokenFileIsATypedError() {
        #expect(throws: MovementModelError.fileIsUnreadable) { try MovementRanker(data: Data("{}".utf8)) }
        let withoutNetworks = #"{"movements":[],"context":[],"muscles":[],"popularity":{},"exercises":{},"muscleOf":{},"nets":[]}"#
        #expect(throws: MovementModelError.sizesDoNotMatch) { try MovementRanker(data: Data(withoutNetworks.utf8)) }
    }
}
