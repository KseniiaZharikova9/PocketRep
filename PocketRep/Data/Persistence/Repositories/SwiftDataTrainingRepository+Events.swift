import Foundation
import SwiftData

extension SwiftDataTrainingRepository: EventStoring {
    func add(_ event: TrainingEvent) throws {
        modelContext.insert(StoredEvent(date: event.date, payload: try JSONEncoder().encode(event)))
        try saveOrRollBack()
    }

    func events() throws -> [TrainingEvent] {
        try modelContext.fetch(FetchDescriptor<StoredEvent>(sortBy: [SortDescriptor(\.date)])).map {
            try JSONDecoder().decode(TrainingEvent.self, from: $0.payload)
        }
    }
}
