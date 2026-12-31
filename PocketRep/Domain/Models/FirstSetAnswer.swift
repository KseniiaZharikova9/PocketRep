import Foundation

/// The user's answer to "How many more could you do?" after the first set.
enum FirstSetAnswer: String, Codable, CaseIterable, Sendable { case zeroToOne, twoToThree, fourToFive, sixOrMore }
