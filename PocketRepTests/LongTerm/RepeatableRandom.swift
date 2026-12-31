import Foundation

/// The same numbers for the same seed, on every computer (SplitMix64).
struct RepeatableRandom: RandomNumberGenerator {
    private static let increment: UInt64 = 0x9E37_79B9_7F4A_7C15
    private static let firstMultiplier: UInt64 = 0xBF58_476D_1CE4_E5B9
    private static let secondMultiplier: UInt64 = 0x94D0_49BB_1331_11EB

    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= Self.increment
        var value = state
        value = (value ^ (value >> 30)) &* Self.firstMultiplier
        value = (value ^ (value >> 27)) &* Self.secondMultiplier
        return value ^ (value >> 31)
    }

    mutating func happens(withChance chance: Double) -> Bool { Double.random(in: 0..<1, using: &self) < chance }

    /// Around zero, with a standard deviation of one (Box-Muller).
    mutating func normal() -> Double {
        let radius = Double.random(in: Double.ulpOfOne..<1, using: &self), angle = Double.random(in: 0..<1, using: &self)
        return (-2 * log(radius)).squareRoot() * cos(2 * .pi * angle)
    }
}
