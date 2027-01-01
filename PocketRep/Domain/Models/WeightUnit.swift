import Foundation

/// What the plates and dumbbells of the user's gym are marked in. Weights are always saved in kilograms.
enum WeightUnit: String, Codable, CaseIterable, Sendable {
    case kilograms, pounds

    private static let kilogramsPerPound = 0.45359237
    /// The same number of pounds is always the same number of kilograms, whichever way it was reached.
    private static let savedFractionsOfAKilogram = 1e9

    private var kilogramsPerUnit: Double { self == .pounds ? Self.kilogramsPerPound : 1 }

    func inKilograms(_ value: Double) -> Double {
        guard self == .pounds else { return value }
        return (value * kilogramsPerUnit * Self.savedFractionsOfAKilogram).rounded() / Self.savedFractionsOfAKilogram
    }

    func value(ofKilograms weight: Double) -> Double { weight / kilogramsPerUnit }

    /// Takes away what the computer added to a number of pounds while it counted.
    func exact(_ weight: Double) -> Double {
        guard self == .pounds else { return weight }
        return inKilograms((value(ofKilograms: weight) * Self.fractionsOfAMark).rounded() / Self.fractionsOfAMark)
    }

    /// False for a weight from a gym with the other unit, which no plate here has. The smallest marks are quarters.
    func isMarked(_ weight: Double) -> Bool {
        let quarters = value(ofKilograms: weight) * Self.quarters
        return abs(quarters - quarters.rounded()) < Self.tolerance
    }

    private static let quarters = 4.0
    private static let fractionsOfAMark = 1000.0
    private static let tolerance = 1e-4
}
