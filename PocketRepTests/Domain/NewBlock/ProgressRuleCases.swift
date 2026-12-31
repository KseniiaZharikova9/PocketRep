import Foundation
import Testing
@testable import PocketRep

/// The researched rules with their examples, from progress-rules.json.
struct ProgressRuleCases: Decodable {
    struct Rules: Decodable {
        struct Stall: Decodable {
            struct First: Decodable { let share: Double }
            let limits: [String: ProgressRules.StallLimit], first: First
        }
        struct Level: Decodable {
            struct Next: Decodable { let months: Int, workouts: Int, blocksDone: Int, shareOfExercisesWithRaisedWeight: Double }
            struct Last: Decodable { let monthsAsIntermediate: Int, workouts: Int }
            let toIntermediate: Next, toAdvanced: Last, noBreakOfDays: Int
        }
        let stall: Stall, level: Level
    }

    struct StallCase: Decodable, CustomTestStringConvertible, Sendable {
        let name: String, level: String
        let newestFirst: [[Double]], cameBackOnDays: [Double], workoutsAndDays: [Double], stalled: Bool
        var testDescription: String { name }

        private enum CodingKeys: String, CodingKey {
            case name, level, cameBackOnDays, stalled
            case newestFirst = "newestFirst_day_liftedKg_reps"
            case workoutsAndDays = "workoutsAndDaysWithoutNewBest"
        }
    }

    struct NextStepCase: Decodable, CustomTestStringConvertible, Sendable {
        let name: String, blocksSinceLastChange: Int, lastChange: BlockAnswers.Answer?, timesDeclined: Int
        let stalled: Bool, lighterIsPossible: Bool, atTopOfEquipment: Bool, offer: String?
        var testDescription: String { name }
    }

    struct VarietyCase: Decodable, CustomTestStringConvertible, Sendable {
        let name: String, blocksInPlan: Int, newBestLastBlock: Bool, mainLiftForStrength: Bool, blocksSinceLastOffer: Int
        let mayBeOffered: Bool
        var testDescription: String { name }
    }

    struct LevelCase: Decodable, CustomTestStringConvertible, Sendable {
        let name: String, level: String, months: Int, workouts: Int, longestBreakDays: Int, blocksDone: Int, shareRaised: Double
        let blocksSinceNo: Int, timesNo: Int, ask: String?
        var testDescription: String { name }
    }

    struct Cases: Decodable { let stall: [StallCase], nextStep: [NextStepCase], variety: [VarietyCase], level: [LevelCase] }

    let cases: Cases
    let rules: Rules

    private enum CodingKeys: String, CodingKey { case cases }

    init(from decoder: any Decoder) throws {
        cases = try decoder.container(keyedBy: CodingKeys.self).decode(Cases.self, forKey: .cases)
        rules = try Rules(from: decoder)
    }

    static let all: ProgressRuleCases? = {
        do {
            return try JSONDecoder().decode(ProgressRuleCases.self, from: Fixture.data("progress-rules"))
        } catch {
            Issue.record(error)
            return nil
        }
    }()

    static func experience(_ name: String) throws -> Experience { try #require(Experience.allCases.first { "\($0)" == name }) }
}
