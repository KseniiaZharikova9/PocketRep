import Foundation
import SwiftData

@Model
final class StoredEvent {
    var date: Date
    var payload: Data

    init(date: Date, payload: Data) {
        self.date = date
        self.payload = payload
    }
}
