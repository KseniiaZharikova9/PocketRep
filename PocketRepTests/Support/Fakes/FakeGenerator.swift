import Foundation
import OSLog
@testable import PocketRep

struct FakeGenerator: PlanGenerating {
    let result: Result<WeekSchedule, any Error>
    func generateSchedule(for profile: UserProfile) async throws -> WeekSchedule { try result.get() }
}
