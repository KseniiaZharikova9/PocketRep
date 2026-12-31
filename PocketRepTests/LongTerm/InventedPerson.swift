import Foundation
import Testing
@testable import PocketRep

/// Somebody who trains for years, from long-term-people.json. Nobody real.
struct InventedPerson: Decodable, CustomTestStringConvertible, Sendable {
    struct Pause: Decodable, Sendable { let afterDay: Int, days: Int }

    let name: String
    let profile: UserProfile
    /// Strength in the end, as a share of the first day.
    let finalStrengthShare: Double
    /// Workouts of one exercise until 63% of that is reached.
    let workoutsToMostOfIt: Double
    /// Says after the middle set how many repetitions were left.
    let answersRepsLeft: Bool
    let breaks: [Pause]

    var testDescription: String { name }

    static let all: [InventedPerson] = {
        do {
            return try JSONDecoder().decode([InventedPerson].self, from: Fixture.data("long-term-people"))
        } catch {
            Issue.record(error)
            return []
        }
    }()
}
