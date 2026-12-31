import Foundation
@testable import PocketRep

/// A week made by a separate version of the model and its rules, written in Python. The person is invented.
struct PlanCase: Decodable {
    private struct File: Decodable { let cases: [PlanCase] }

    let sex: Sex
    let age: Int
    let level: String
    let split: String
    let days: Int
    let limitations: Set<Limitation>
    let barTooHeavy: Bool
    let slots: [[MuscleGroup]]
    /// In the order they were chosen.
    let week: [[Exercise.ID]]

    static func all() throws -> [PlanCase] { try JSONDecoder().decode(File.self, from: Fixture.data("plan-cases")).cases }

    var profile: UserProfile {
        UserProfile(
            age: age, sex: sex, experience: level == "beginner" ? .beginner : level == "intermediate" ? .intermediate : .advanced,
            daysPerWeek: days, limitations: limitations, preferredSplit: split == "fullBody" ? .fullBody : .upperLower)
    }

    func rules() throws -> TrainingRules { try .test(starting: ReadyForBar(base: try .test(), isReady: !barTooHeavy)) }
}
