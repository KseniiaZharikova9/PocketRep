import Foundation

/// The user's answer to "How many more could you do?" after the first set.
enum FirstSetAnswer: String, Codable, CaseIterable, Sendable {
    case zeroToOne, twoToThree, fourToFive, sixOrMore

    private static let fewestRepsLeftByAnswer: [FirstSetAnswer: Int] = [
        .zeroToOne: 0, .twoToThree: 2, .fourToFive: 4, .sixOrMore: 6,
    ]

    /// The lower end of the answer, which is certain.
    var fewestRepsLeft: Int { Self.fewestRepsLeftByAnswer[self] ?? 0 }
}
