/// Wraps any generator, so no plan reaches the user unchecked.
struct ValidatedPlanGenerator: PlanGenerating {
    let base: any PlanGenerating
    let validator: PlanValidator

    func generateSchedule(for profile: UserProfile) async throws -> WeekSchedule {
        let schedule = try await base.generateSchedule(for: profile)
        let issues = validator.issues(in: schedule, for: profile)
        guard issues.isEmpty else { throw PlanError.unsafePlan(issues) }
        return schedule
    }
}
