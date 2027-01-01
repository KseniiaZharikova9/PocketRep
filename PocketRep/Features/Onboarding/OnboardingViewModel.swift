import Foundation
import Observation

@MainActor
@Observable
final class OnboardingViewModel {
    var profile = UserProfile() {
        didSet { if profile != oldValue { error = nil } }
    }
    private(set) var isGenerating = false
    /// What the user has answered. The values before that are only where a wheel starts.
    private(set) var answered: Set<Question> = []
    private(set) var trainingDays: Set<Weekday>
    /// Made, but not opened yet.
    private(set) var plan: TrainingPlan?
    private(set) var isOpening = false
    private(set) var error: PlanError?

    private let generator: any PlanGenerating
    private let logger: any AppLogger
    private let now: () -> Date
    private let weightUnit: () -> WeightUnit
    private let saveTrainingDays: (Set<Weekday>) -> Void
    private let onComplete: (TrainingPlan) async -> Void

    /// - Parameter trainingDays: chosen for an earlier plan.
    init(
        generator: any PlanGenerating, logger: any AppLogger, now: @escaping () -> Date = { .now },
        weightUnit: @escaping () -> WeightUnit = { .kilograms },
        trainingDays: Set<Weekday> = [], saveTrainingDays: @escaping (Set<Weekday>) -> Void = { _ in },
        onComplete: @escaping (TrainingPlan) async -> Void
    ) {
        self.generator = generator
        self.logger = logger
        self.now = now
        self.weightUnit = weightUnit
        self.trainingDays = trainingDays.trainingDaysProblem == nil ? trainingDays : .suggestedTrainingDays
        self.saveTrainingDays = saveTrainingDays
        self.onComplete = onComplete
        profile.daysPerWeek = self.trainingDays.count
    }

    enum Question: CaseIterable { case sex, age, height, weight, goal, experience }

    var sex: Sex? { answered.contains(.sex) ? profile.sex : nil }
    var goal: Goal? { answered.contains(.goal) ? profile.goal : nil }
    var experience: Experience? { answered.contains(.experience) ? profile.experience : nil }

    func choose(_ sex: Sex) {
        profile.sex = sex
        answered.insert(.sex)
    }

    func choose(_ goal: Goal) {
        profile.goal = goal
        answered.insert(.goal)
    }

    func choose(_ experience: Experience) {
        profile.experience = experience
        answered.insert(.experience)
    }

    func confirm(_ question: Question) { answered.insert(question) }

    func isComplete(_ step: OnboardingStep) -> Bool {
        answered.isSuperset(of: step.questions) && (step != .training || trainingDays.trainingDaysProblem == nil)
    }

    /// The plan gets as many workouts as there are days.
    func toggle(_ day: Weekday) {
        trainingDays.formSymmetricDifference([day])
        if trainingDays.trainingDaysProblem == nil { profile.daysPerWeek = trainingDays.count }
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
        profile.gymUnit = weightUnit()
        let profile = profile
        do {
            let schedule = try await logger.measuring(.creatingPlan) { try await generator.generateSchedule(for: profile) }
            plan = TrainingPlan(profile: profile, schedule: schedule)
        } catch is CancellationError {
            return
        } catch {
            logger.report(.planNotCreated, cause: error)
            self.error = error as? PlanError ?? .generationFailed
        }
    }

    /// Saves the plan and opens it.
    func openPlan() async {
        guard let plan, !isOpening else { return }
        isOpening = true
        defer { isOpening = false }
        saveTrainingDays(trainingDays)
        await onComplete(plan)
    }

    /// Back to the answers.
    func changeAnswers() { plan = nil }
}

extension OnboardingStep {
    /// What has to be answered before going on. The rest has a sensible start or can be left out.
    var questions: Set<OnboardingViewModel.Question> {
        switch self {
        case .aboutYou: [.sex, .age, .height, .weight]
        case .training: [.goal, .experience]
        }
    }
}
