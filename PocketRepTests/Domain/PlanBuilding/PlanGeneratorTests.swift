import Foundation
import MovementChoice
import Synchronization
import Testing
@testable import PocketRep

/// A new plan comes from the model, and from the rules when the model cannot make one.
struct PlanGeneratorTests {
    private let rules: TrainingRules
    private let profile = UserProfile(experience: .intermediate)

    init() throws { rules = try .test() }

    private func generator(_ model: any MovementScoring, onFailure: @escaping @Sendable (any Error) -> Void = { _ in })
        -> PlanGeneratorWithFallback
    {
        let validator = PlanValidator(rules: rules), chooser = ModelExerciseChooser(selector: rules.selector, scoring: model)
        return PlanGeneratorWithFallback(
            preferred: ValidatedPlanGenerator(
                base: ModelPlanGenerator(planBuilder: TrainingPlanBuilder(rules: rules, chooser: chooser), scoring: model),
                validator: validator),
            fallback: ValidatedPlanGenerator(
                base: RulesPlanGenerator(planBuilder: TrainingPlanBuilder(rules: rules)), validator: validator),
            onFailure: onFailure)
    }

    /// The first plan waits for the file, so it does not depend on how fast somebody answers the questions.
    @MainActor @Test func theAppMakesNewPlansWithTheModel() async throws {
        let logger = RecordingLogger()
        let app = AppDependencies.make(
            language: .test(), diagnostics: DiagnosticsService(connection: nil, store: FakeConsentStore(), countries: FakeStoreCountry()),
            logger: logger
        ) { throw FakeError() }
        let plan = try await app.generator.generateSchedule(for: profile)
        #expect(plan == (try await TrainingPlanBuilder.withModel(rules).makeSchedule(for: profile)))
        #expect(plan != (try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile)))
        #expect(logger.problems.isEmpty)
    }

    @Test(arguments: ["", "{}", #"{"movements":["row"],"context":[],"muscles":[],"exercises":{},"nets":[]}"#])
    func aDamagedFileLeavesThePlanToTheRules(content: String) async throws {
        let failures = Mutex(0)
        let damaged = MovementModelAdapter(logger: .test) { try MovementModel(data: Data(content.utf8)) }
        let plan = try await generator(damaged) { _ in failures.withLock { $0 += 1 } }.generateSchedule(for: profile)
        #expect(plan == (try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile)))
        #expect(failures.withLock { $0 } == 1)
    }

    @Test func aPlanThatBreaksARuleIsReplaced() async throws {
        let wrong = WeekSchedule(days: [])
        let validator = PlanValidator(rules: rules), right = try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile)
        let plan = try await PlanGeneratorWithFallback(
            preferred: ValidatedPlanGenerator(base: FakeGenerator(result: .success(wrong)), validator: validator),
            fallback: FakeGenerator(result: .success(right))
        ) { #expect($0 is PlanError) }.generateSchedule(for: profile)
        #expect(plan == right)
    }

    @Test func aCancelledTaskMakesNoOtherPlan() async throws {
        let right = try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile)
        await #expect(throws: CancellationError.self) {
            try await PlanGeneratorWithFallback(
                preferred: FakeGenerator(result: .failure(CancellationError())), fallback: FakeGenerator(result: .success(right))
            ) { _ in }.generateSchedule(for: profile)
        }
    }

    @Test func aPlanIsReadyAtOnce() async throws {
        let model = await MovementModelAdapter.loaded(), clock = ContinuousClock()
        let time = try await clock.measure { _ = try await generator(model).generateSchedule(for: profile) }
        print("TIME one plan \(time)")
        #expect(time < .seconds(2))
    }
}
