import Foundation

/// A prediction with the weight it was made for, as shown in the app. Kept beside the result.
struct RecordedPrediction: Codable, Hashable, Sendable {
    let weightKg: Double
    let repsToLimit: Double
    let mayBeUsed: Bool
    let outcomes: Int
    /// Only in records of earlier versions, which could keep a weight because of a prediction.
    var isHeld = false
}
