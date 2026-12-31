import Foundation
import SwiftData

/// A plan that was set aside instead of deleted.
@Model
final class StoredEarlierPlan {
    var date: Date
    var reason: String
    /// Ends with the first workout after it was set aside.
    var isOffered: Bool
    /// Exactly as it was stored, also when this version cannot read it.
    var payload: Data

    init(date: Date, reason: SetAsideReason, payload: Data) {
        self.date = date
        self.reason = reason.rawValue
        isOffered = reason == .replaced
        self.payload = payload
    }
}
