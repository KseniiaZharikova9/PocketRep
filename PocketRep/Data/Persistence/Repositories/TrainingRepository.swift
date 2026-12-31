import Foundation
import SwiftData

/// Keeps the user's current plan.
protocol PlanStoring: Sendable {
    func load() async throws -> TrainingPlan?
    func save(_ plan: TrainingPlan) async throws
}

/// Keeps the workout in progress and turns it into a finished one.
protocol WorkoutRecording: Sendable {
    func loadDraft() async throws -> WorkoutDraft?
    func save(_ draft: WorkoutDraft) async throws
    func discardDraft() async throws
    /// Saves the workout and removes the draft together.
    func finish(_ workout: WorkoutLog) async throws
}

/// Finished workouts. They stay when the plan changes.
protocol HistoryStoring: Sendable {
    /// Newest first.
    func workouts() async throws -> [WorkoutLog]
    func add(_ workout: WorkoutLog) async throws
    func update(_ workout: WorkoutLog) async throws
    func delete(_ id: WorkoutLog.ID) async throws
}

/// Decisions about the training. They stay when the plan changes.
protocol EventStoring: Sendable {
    func add(_ event: TrainingEvent) async throws
    /// Oldest first.
    func events() async throws -> [TrainingEvent]
}

typealias TrainingRepository = PlanStoring & PreviousPlanStoring & WorkoutRecording & HistoryStoring & EventStoring
