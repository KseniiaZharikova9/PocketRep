import Foundation
import OSLog
@testable import PocketRep

/// An in-memory store that records what happens to its data and can fail on request.
actor FakeRepository: PlanStoring {
    private(set) var plan: TrainingPlan?
    private(set) var previousPlan: TrainingPlan?
    private(set) var startOverCount = 0
    private let fails: Bool

    init(plan: TrainingPlan? = nil, fails: Bool = false) {
        self.plan = plan
        self.fails = fails
    }

    func load() throws -> TrainingPlan? {
        if fails { throw FakeError() }
        return plan
    }

    func save(_ plan: TrainingPlan) throws {
        if fails { throw FakeError() }
        self.plan = plan
    }
}

extension FakeRepository: PreviousPlanStoring {
    func startOver() throws {
        if fails { throw FakeError() }
        startOverCount += 1
        (previousPlan, plan) = (plan, nil)
    }
    func saveRebuilt(_ plan: TrainingPlan) throws { try save(plan) }
    func loadPreviousPlan() throws -> TrainingPlan? {
        if fails { throw FakeError() }
        return previousPlan
    }
    func bringBackPreviousPlan() throws -> TrainingPlan {
        guard !fails, let previousPlan else { throw FakeError() }
        (self.previousPlan, plan) = (plan, previousPlan)
        return previousPlan
    }
}

extension FakeRepository: WorkoutRecording, HistoryStoring, EventStoring {
    func add(_ event: TrainingEvent) throws { if fails { throw FakeError() } }
    func events() throws -> [TrainingEvent] { [] }
    func loadDraft() throws -> WorkoutDraft? {
        if fails { throw FakeError() }
        return nil
    }
    func save(_ draft: WorkoutDraft) throws { if fails { throw FakeError() } }
    func discardDraft() throws { if fails { throw FakeError() } }
    func finish(_ workout: WorkoutLog) throws { if fails { throw FakeError() } }
    func workouts() throws -> [WorkoutLog] {
        if fails { throw FakeError() }
        return []
    }
    func add(_ workout: WorkoutLog) throws { if fails { throw FakeError() } }
    func update(_ workout: WorkoutLog) throws { if fails { throw FakeError() } }
    func delete(_ id: WorkoutLog.ID) throws { if fails { throw FakeError() } }
}
