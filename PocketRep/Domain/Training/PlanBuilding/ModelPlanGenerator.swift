/// Makes a plan with the exercises the trained model chooses.
struct ModelPlanGenerator: PlanGenerating {
    let planBuilder: TrainingPlanBuilder
    let scoring: any MovementScoring

    func generateSchedule(for profile: UserProfile) async throws -> WeekSchedule {
        await scoring.load()
        try Task.checkCancellation()
        return try planBuilder.makeSchedule(for: profile)
    }
}
