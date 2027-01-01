import Foundation
import Observation

@MainActor
@Observable
final class OnboardingViewModel {
    var profile = UserProfile() {
        didSet { if profile != oldValue { error = nil } }
    }
    private(set) var isGenerating = false
    private(set) var error: PlanError?

    private let generator: any PlanGenerating
    private let logger: any AppLogger
    private let now: () -> Date
    private let onComplete: (TrainingPlan) async -> Void

    init(
        generator: any PlanGenerating, logger: any AppLogger, now: @escaping () -> Date = { .now },
        onComplete: @escaping (TrainingPlan) async -> Void
    ) {
        self.generator = generator
        self.logger = logger
        self.now = now
        self.onComplete = onComplete
    }

    func toggle(_ limitation: Limitation) {
        profile.limitations.formSymmetricDifference([limitation])
    }

    func finished(_ step: OnboardingStep) { logger.record(.onboardingStepFinished(step.number)) }

    func createPlan() async {
        guard !isGenerating else { return }
        isGenerating = true
        error = nil
        defer { isGenerating = false }
        profile.setAge(profile.age, on: now())
        profile.weightCheckedAt = now()
        let profile = profile
        do {
            let schedule = try await logger.measuring(.creatingPlan) { try await generator.generateSchedule(for: profile) }
            await onComplete(TrainingPlan(profile: profile, schedule: schedule))
        } catch is CancellationError {
            return
        } catch {
            logger.report(.planNotCreated, cause: error)
            self.error = error as? PlanError ?? .generationFailed
        }
    }
}
