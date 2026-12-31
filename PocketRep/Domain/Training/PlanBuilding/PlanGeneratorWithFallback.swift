/// Tries one way to make a plan, and another one when it fails.
struct PlanGeneratorWithFallback: PlanGenerating {
    let preferred: any PlanGenerating
    let fallback: any PlanGenerating
    let onFailure: @Sendable (any Error) -> Void

    func generateSchedule(for profile: UserProfile) async throws -> WeekSchedule {
        do {
            return try await preferred.generateSchedule(for: profile)
        } catch let error as CancellationError {
            throw error
        } catch {
            onFailure(error)
            return try await fallback.generateSchedule(for: profile)
        }
    }
}
