/// Makes a plan with the fixed rules.
struct RulesPlanGenerator: PlanGenerating {
    let planBuilder: TrainingPlanBuilder

    func generateSchedule(for profile: UserProfile) async throws -> WeekSchedule {
        try Task.checkCancellation()
        return try planBuilder.makeSchedule(for: profile)
    }
}
