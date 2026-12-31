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
    private let now: () -> Date
    private let onComplete: (TrainingPlan) async -> Void

    init(generator: any PlanGenerating, now: @escaping () -> Date = { .now }, onComplete: @escaping (TrainingPlan) async -> Void) {
        self.generator = generator
        self.now = now
        self.onComplete = onComplete
    }

    var birthYears: [Int] { UserProfile.birthYearChoices(on: now()) }
    var birthYear: Int {
        get { profile.birthYear(ifAgeIsFrom: now()) }
        set { profile.setBirthYear(newValue, on: now()) }
    }

    func toggle(_ limitation: Limitation) {
        profile.limitations.formSymmetricDifference([limitation])
    }

    func createPlan() async {
        guard !isGenerating else { return }
        isGenerating = true
        error = nil
        defer { isGenerating = false }
        birthYear = birthYear
        profile.weightCheckedAt = now()
        let profile = profile
        do {
            let schedule = try await generator.generateSchedule(for: profile)
            await onComplete(TrainingPlan(profile: profile, schedule: schedule))
        } catch is CancellationError {
            return
        } catch {
            self.error = error as? PlanError ?? .generationFailed
        }
    }
}
