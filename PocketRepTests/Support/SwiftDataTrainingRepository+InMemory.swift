import Foundation
import SwiftData
import Testing
@testable import PocketRep

extension SwiftDataTrainingRepository {
    static func inMemory() throws -> SwiftDataTrainingRepository {
        SwiftDataTrainingRepository(modelContainer: try .training(ModelConfiguration(isStoredInMemoryOnly: true)))
    }
}
