/// Produces a plan. Every implementation is checked by the same validator.
/// Implementations throw `PlanError`, or `CancellationError` when the task is cancelled.
protocol PlanGenerating: Sendable {
    func generateSchedule(for profile: UserProfile) async throws -> WeekSchedule
}
