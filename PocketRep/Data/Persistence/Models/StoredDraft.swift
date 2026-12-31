import Foundation
import SwiftData

/// At most one row: the workout in progress.
@Model
final class StoredDraft {
    var payload: Data

    init(payload: Data) { self.payload = payload }
}
