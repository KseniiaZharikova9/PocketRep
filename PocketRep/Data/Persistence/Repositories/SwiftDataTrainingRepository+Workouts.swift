import Foundation
import SwiftData

extension SwiftDataTrainingRepository: WorkoutRecording {
    func loadDraft() throws -> WorkoutDraft? {
        try modelContext.fetch(FetchDescriptor<StoredDraft>()).first
            .map { try JSONDecoder().decode(WorkoutDraft.self, from: $0.payload) }
    }

    func save(_ draft: WorkoutDraft) throws {
        let payload = try JSONEncoder().encode(draft)
        if let stored = try modelContext.fetch(FetchDescriptor<StoredDraft>()).first {
            stored.payload = payload
        } else {
            modelContext.insert(StoredDraft(payload: payload))
        }
        try saveOrRollBack()
    }

    func discardDraft() throws {
        try deleteDrafts()
        try saveOrRollBack()
    }

    func finish(_ workout: WorkoutLog) throws {
        let payload = try JSONEncoder().encode(workout)
        modelContext.insert(StoredWorkout(finishedAt: workout.finishedAt, dayID: workout.position.day, payload: payload))
        try endOffers()
        try deleteDrafts()
        try saveOrRollBack()
    }

    func deleteDrafts() throws {
        for draft in try modelContext.fetch(FetchDescriptor<StoredDraft>()) { modelContext.delete(draft) }
    }
}

extension SwiftDataTrainingRepository: HistoryStoring {
    private struct WorkoutNotFound: Error {}

    func workouts() throws -> [WorkoutLog] {
        try modelContext.fetch(FetchDescriptor<StoredWorkout>(sortBy: [SortDescriptor(\.finishedAt, order: .reverse)]))
            .map { try JSONDecoder().decode(WorkoutLog.self, from: $0.payload) }
    }

    /// Unlike `finish`, this keeps the workout in progress.
    func add(_ workout: WorkoutLog) throws {
        modelContext.insert(
            StoredWorkout(finishedAt: workout.finishedAt, dayID: workout.position.day, payload: try JSONEncoder().encode(workout)))
        try endOffers()
        try saveOrRollBack()
    }

    func update(_ workout: WorkoutLog) throws {
        let payload = try JSONEncoder().encode(workout)
        try stored(workout.id).payload = payload
        try saveOrRollBack()
    }

    func delete(_ id: WorkoutLog.ID) throws {
        modelContext.delete(try stored(id))
        try saveOrRollBack()
    }

    private func stored(_ id: WorkoutLog.ID) throws -> StoredWorkout {
        let descriptor = FetchDescriptor<StoredWorkout>(predicate: #Predicate { $0.finishedAt == id })
        guard let stored = try modelContext.fetch(descriptor).first else { throw WorkoutNotFound() }
        return stored
    }
}
