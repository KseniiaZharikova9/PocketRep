import Foundation

/// Whether the user can lift an empty bar in an exercise.
enum EmptyBarAnswer: String, Codable, Sendable {
    case yes, no
    /// Said no although the results were good enough. Not asked again.
    case noToOffer
}
