import Foundation
import Testing
@testable import PocketRep

/// The parts of the store that work on their own.
@MainActor
struct TrainingStoreHelperTests {
    /// Keeps the drafts in the order in which their saving ended. The first save takes the longest.
    private actor SlowDrafts: WorkoutRecording {
        private(set) var saved: [Int] = []
        private let failing: Int?

        init(failing: Int? = nil) { self.failing = failing }

        func save(_ draft: WorkoutDraft) async throws {
            if draft.index == 0 { try await Task.sleep(for: .milliseconds(50)) }
            if draft.index == failing { throw FakeError() }
            saved.append(draft.index)
        }
        func loadDraft() -> WorkoutDraft? { nil }
        func discardDraft() {}
        func finish(_ workout: WorkoutLog) {}
    }

    private func draft(_ index: Int) -> WorkoutDraft {
        var draft = WorkoutDraft(position: WorkoutPosition(block: 1, week: 1, day: 1), startedAt: .now, entries: [])
        draft.index = index
        return draft
    }

    @Test func draftsAreSavedInTheOrderOfTheChanges() async {
        let repository = SlowDrafts(), saver = DraftSaver(repository: repository)
        for index in 0..<3 { saver.save(draft(index)) { _ in Issue.record("not saved") } }
        await saver.finish()
        #expect(await repository.saved == [0, 1, 2])
    }

    @Test func aDraftThatIsNotSavedDoesNotStopTheNextOne() async {
        let repository = SlowDrafts(failing: 0), saver = DraftSaver(repository: repository)
        var failures = 0
        for index in 0..<2 { saver.save(draft(index)) { _ in failures += 1 } }
        await saver.finish()
        #expect(await repository.saved == [1] && failures == 1)
    }

    @Test func theLatestPredictionStaysAndItsAnswersCanBeForgotten() async throws {
        let answer = RecordedPrediction(weightKg: 20, repsToLimit: 10, mayBeUsed: true, outcomes: 5), plan = try TrainingPlan.sample()
        let predictor = PersonalPredictor { _, workouts, _ in
            PersonalPredictions(status: workouts.isEmpty ? .notBetter : .moreAccurate, bySeries: ["series": answer])
        }
        #expect(predictor.predictions == .none)
        let workout = draft(0).log(finishedAt: .now)
        predictor.refresh(plan: plan, workouts: [], now: .now)
        predictor.refresh(plan: plan, workouts: [workout], now: .now)
        await predictor.finish()
        #expect(predictor.predictions == PersonalPredictions(status: .moreAccurate, bySeries: ["series": answer]))
        predictor.forgetAnswers()
        #expect(predictor.predictions == PersonalPredictions(status: .moreAccurate, bySeries: [:]))
    }

    @Test func aDecisionIsKeptWithItsDate() async throws {
        let repository = try SwiftDataTrainingRepository.inMemory(), logger = RecordingLogger()
        let date = Date(timeIntervalSince1970: 1_000_000)
        await TrainingEventRecorder(repository: repository, logger: logger, now: { date }).note(.blockStarted(2))
        #expect(try await repository.events() == [TrainingEvent(date: date, kind: .blockStarted(2))])
        #expect(logger.events == [TrainingEvent.Kind.blockStarted(2).appEvent] && logger.problems.isEmpty)
    }

    @Test func aDecisionThatIsNotSavedIsOnlyLogged() async {
        let logger = RecordingLogger()
        await TrainingEventRecorder(repository: FakeRepository(fails: true), logger: logger, now: { .now }).note(.blockStarted(2))
        #expect(logger.problems == [.eventNotSaved])
    }
}
