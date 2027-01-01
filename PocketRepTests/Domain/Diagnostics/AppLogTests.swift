import Foundation
import Testing
@testable import PocketRep

@MainActor
struct AppLogTests {
    private struct Failure: Error {}

    @Test func aDecisionIsLoggedWithoutWhatItWasAbout() {
        let kinds: [TrainingEvent.Kind] = [
            .swapped(from: "bench-press", to: "push-up", day: 1), .planChanged([.protected([.knee]), .bodyWeight(81.5)]),
            .adjusted(.hurts(.knee), .applied), .changeUndone([.protected([.knee])]), .blockStarted(2),
        ]
        let logged = kinds.map(\.appEvent).map { "\($0.name) \($0.details)" }.joined()
        for secret in ["bench-press", "push-up", "knee", "81.5"] { #expect(!logged.contains(secret)) }
        #expect(kinds.map(\.appEvent).contains(.adjustmentAnswered(.applied)))
    }

    @Test func anErrorIsNamedWithoutItsValues() {
        #expect(ErrorCode(PlanError.unsafePlan([])).description == "PlanError.unsafePlan")
        #expect(ErrorCode(PlanError.noSafeExercise(.back)).description == "PlanError.incompleteWeek")
        #expect(ErrorCode(PlanError.generationFailed).description == "PlanError.generationFailed")
        let deeper = NSError(domain: "Inner", code: 2, userInfo: [NSLocalizedDescriptionKey: "81.5 kg"])
        let error = NSError(domain: "Outer", code: 1, userInfo: [NSUnderlyingErrorKey: deeper])
        #expect(ErrorCode(error).description == "Outer 1 < Inner 2")
    }

    @Test func aWorkoutLeavesItsTrace() async throws {
        let logger = RecordingLogger()
        let user = try await TrainingScenario(repository: FakeRepository(), logger: logger)
        try await user.train()
        #expect(logger.events == [.workoutStarted, .workoutFinished])
        #expect(logger.problems.isEmpty)
    }

    @Test func aFailedSaveIsReported() async throws {
        let logger = RecordingLogger()
        let store = TrainingStore(
            plan: try .sample(), repository: FakeRepository(fails: true), editor: TrainingPlanEditor(rules: try .test()), logger: logger)
        await store.load()
        await store.confirmBodyWeight(on: .now)
        #expect(logger.problems == [.workoutsUnreadable, .workoutNotSaved])
    }

    @Test func workIsTimedAlsoWhenItFails() async {
        let logger = RecordingLogger()
        await #expect(throws: Failure.self) { try await logger.measuring(.creatingPlan) { () async throws -> Void in throw Failure() } }
        #expect(logger.work == [.creatingPlan])
    }

    /// Otherwise every start of the app would report the same problem.
    @Test func theAppStartsWithoutAProblem() {
        let logger = RecordingLogger()
        _ = AppDependencies.make(
            language: .test(), diagnostics: DiagnosticsService(connection: nil, store: FakeConsentStore(), countries: FakeStoreCountry()),
            logger: logger
        ) { FakeRepository() }
        #expect(logger.problems.isEmpty)
    }
}
