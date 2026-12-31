import Foundation

/// How many more repetitions were possible after the last set.
enum RepsInReserveAnswer: Int, Codable, CaseIterable, Sendable {
    case zero, one, two, three
    /// Four or more. Too far from the limit to say anything exact.
    case many
}
