import Foundation

/// The last break the user was asked about.
struct AnsweredBreak: Codable, Hashable, Sendable {
    let last: WorkoutLog.ID
    let isLong: Bool
}
