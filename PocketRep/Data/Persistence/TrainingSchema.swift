import SwiftData

/// Every version of the database that was ever installed. Each step only adds a table, so nothing is lost.
enum TrainingSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredProgram.self] }
}

enum TrainingSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredProgram.self, StoredWorkout.self] }
}

enum TrainingSchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredProgram.self, StoredWorkout.self, StoredDraft.self] }
}

enum TrainingSchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredProgram.self, StoredWorkout.self, StoredDraft.self, StoredEvent.self] }
}

enum TrainingSchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)
    static var models: [any PersistentModel.Type] { TrainingSchemaV4.models + [StoredEarlierPlan.self] }
}
