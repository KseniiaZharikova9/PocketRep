import Foundation
import SwiftData

@Model
final class StoredWorkout {
    var finishedAt: Date
    var dayID: Int
    var payload: Data

    init(finishedAt: Date, dayID: Int, payload: Data) {
        self.finishedAt = finishedAt
        self.dayID = dayID
        self.payload = payload
    }
}
