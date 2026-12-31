import Foundation
import OSLog
@testable import PocketRep

extension TrainingPlan {
    static func sample(_ profile: UserProfile = UserProfile()) throws -> TrainingPlan {
        let planBuilder = TrainingPlanBuilder(rules: try .test())
        return TrainingPlan(profile: profile, schedule: try planBuilder.makeSchedule(for: profile))
    }
}
