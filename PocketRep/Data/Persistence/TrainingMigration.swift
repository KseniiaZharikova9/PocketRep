import SwiftData

enum TrainingMigration: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [TrainingSchemaV1.self, TrainingSchemaV2.self, TrainingSchemaV3.self, TrainingSchemaV4.self, TrainingSchemaV5.self]
    }
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: TrainingSchemaV1.self, toVersion: TrainingSchemaV2.self),
            .lightweight(fromVersion: TrainingSchemaV2.self, toVersion: TrainingSchemaV3.self),
            .lightweight(fromVersion: TrainingSchemaV3.self, toVersion: TrainingSchemaV4.self),
            .lightweight(fromVersion: TrainingSchemaV4.self, toVersion: TrainingSchemaV5.self),
        ]
    }
}

extension ModelContainer {
    /// The current database, brought up to date from any earlier version.
    static func training(_ configuration: ModelConfiguration = ModelConfiguration()) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: TrainingSchemaV5.self),
            migrationPlan: TrainingMigration.self, configurations: configuration)
    }
}
