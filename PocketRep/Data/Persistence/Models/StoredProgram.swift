import Foundation
import SwiftData

@Model
final class StoredProgram {
    var createdAt: Date
    var payload: Data

    init(createdAt: Date, payload: Data) {
        self.createdAt = createdAt
        self.payload = payload
    }
}
