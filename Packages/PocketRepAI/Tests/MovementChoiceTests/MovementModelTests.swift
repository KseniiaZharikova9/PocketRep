import Foundation
import MovementChoice
import Testing

struct MovementModelTests {
    /// One free place in a workout, with the scores of a separate version written with numpy.
    private struct SwapCase: Decodable {
        let person: [Int]
        let workout: Set<String>
        let muscle: String
        let best: [String]
        let scores: [Double]

        /// The inputs as they are in the file: male, female, trained, untrained, under 35, 35 to 59, 60 and older.
        var input: WorkoutInput {
            let ages = [20, 45, 70]
            let age = zip(person.suffix(ages.count), ages).first { $0.0 == 1 }?.1
            let sex: TrainedPerson.Sex? = person[0] == 1 ? .male : person[1] == 1 ? .female : nil
            let isTrained: Bool? = person[2] == 1 ? true : person[3] == 1 ? false : nil
            return WorkoutInput(
                person: TrainedPerson(sex: sex, age: age, isTrained: isTrained), movements: workout, placesLeft: [muscle: 1])
        }
    }

    private static let caseCount = 46
    private static let roundingOfTheFile = 0.001
    private let model: MovementModel

    init() throws { model = try MovementModel() }

    @Test func theScoresMatchTheReference() throws {
        let file = try #require(Bundle.module.url(forResource: "SwapCases", withExtension: "json"))
        let cases = try JSONDecoder().decode([SwapCase].self, from: Data(contentsOf: file))
        #expect(cases.count == Self.caseCount)
        for item in cases {
            let scores = model.scores(for: item.input)
            for (movement, expected) in zip(item.best, item.scores) {
                #expect(abs(try #require(scores[movement]) - expected) < Self.roundingOfTheFile)
            }
            #expect(item.best.sorted { scores[$0, default: 0] > scores[$1, default: 0] } == item.best)
        }
    }

    @Test func theSameQuestionGetsTheSameAnswer() {
        let input = WorkoutInput(
            person: TrainedPerson(sex: nil, age: 40, isTrained: false), movements: ["row"], placesLeft: ["quads": 1, "chest": 1])
        #expect(model.scores(for: input) == model.scores(for: input))
    }

    @Test func anUnknownExerciseHasNoMovement() {
        #expect(model.movement(of: "unknown") == nil)
        #expect(model.movement(of: "leg-press") != nil)
    }

    @Test func aBrokenFileIsATypedError() {
        #expect(throws: MovementModelError.fileIsUnreadable) { try MovementModel(data: Data("{}".utf8)) }
        let withoutNetworks = #"{"movements":[],"context":[],"muscles":[],"exercises":{},"nets":[]}"#
        #expect(throws: MovementModelError.sizesDoNotMatch) { try MovementModel(data: Data(withoutNetworks.utf8)) }
    }
}
