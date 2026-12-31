import Foundation
import SwiftData

@ModelActor
actor SwiftDataTrainingRepository: PlanStoring {
    func load() throws -> TrainingPlan? {
        var descriptor = FetchDescriptor<StoredProgram>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
            .map { try JSONDecoder().decode(TrainingPlan.self, from: $0.payload) }
    }

    func save(_ plan: TrainingPlan) throws {
        try replacePlan(with: plan, setAsideAs: nil)
    }

    func replacePlan(with plan: TrainingPlan, setAsideAs reason: SetAsideReason?) throws {
        let payload = try JSONEncoder().encode(plan)
        try removePlans(setAsideAs: reason)
        modelContext.insert(StoredProgram(createdAt: .now, payload: payload))
        try saveOrRollBack()
    }

    /// A failed save must not leave half of its changes behind for the next one.
    func saveOrRollBack() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}

extension SwiftDataTrainingRepository {
    /// Opens the database off the main actor. Never deletes or replaces an existing store.
    @concurrent
    static func open() async throws -> any TrainingRepository {
        SwiftDataTrainingRepository(modelContainer: try .training())
    }
}
