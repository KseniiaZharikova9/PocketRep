import Foundation
import SwiftData

extension SwiftDataTrainingRepository: PreviousPlanStoring {
    private enum PreviousPlanError: Error { case none, workoutInProgress }

    func startOver() throws {
        try removePlans(setAsideAs: .replaced)
        try deleteDrafts()
        try saveOrRollBack()
    }

    func saveRebuilt(_ plan: TrainingPlan) throws { try replacePlan(with: plan, setAsideAs: .rebuilt) }

    func loadPreviousPlan() throws -> TrainingPlan? { try offered().flatMap { Self.plan(in: $0.payload) } }

    func bringBackPreviousPlan() throws -> TrainingPlan {
        guard let previousPlan = try offered(), let plan = Self.plan(in: previousPlan.payload) else { throw PreviousPlanError.none }
        guard try loadDraft() == nil else { throw PreviousPlanError.workoutInProgress }
        let payload = previousPlan.payload
        modelContext.delete(previousPlan)
        try removePlans(setAsideAs: .replaced)
        modelContext.insert(StoredProgram(createdAt: .now, payload: payload))
        try saveOrRollBack()
        return plan
    }

    /// Part of saving a finished workout.
    func endOffers() throws {
        for stored in try modelContext.fetch(FetchDescriptor<StoredEarlierPlan>()) where stored.isOffered { stored.isOffered = false }
    }

    /// Takes the stored plans away for a new one. One that cannot be read is always set aside.
    func removePlans(setAsideAs reason: SetAsideReason?) throws {
        for stored in try modelContext.fetch(FetchDescriptor<StoredProgram>()) {
            if Self.plan(in: stored.payload) == nil {
                modelContext.insert(StoredEarlierPlan(date: .now, reason: .unreadable, payload: stored.payload))
            } else if let reason {
                try forget(reason)
                modelContext.insert(StoredEarlierPlan(date: .now, reason: reason, payload: stored.payload))
            }
            modelContext.delete(stored)
        }
    }

    /// Makes room for the next one, because only the last is kept.
    private func forget(_ reason: SetAsideReason) throws {
        for stored in try modelContext.fetch(FetchDescriptor<StoredEarlierPlan>()) where stored.reason == reason.rawValue {
            if Self.plan(in: stored.payload) == nil {
                (stored.reason, stored.isOffered) = (SetAsideReason.unreadable.rawValue, false)
            } else {
                modelContext.delete(stored)
            }
        }
    }

    private func offered() throws -> StoredEarlierPlan? {
        try modelContext.fetch(FetchDescriptor<StoredEarlierPlan>(sortBy: [SortDescriptor(\.date, order: .reverse)])).first(
            where: \.isOffered)
    }

    private static func plan(in payload: Data) -> TrainingPlan? { try? JSONDecoder().decode(TrainingPlan.self, from: payload) }
}
