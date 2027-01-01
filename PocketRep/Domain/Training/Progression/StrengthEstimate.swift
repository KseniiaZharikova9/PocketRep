/// Epley: the one repetition maximum is the weight times 1 + repetitions / 30.
enum StrengthEstimate {
    static let repsThatDoubleTheMaximum = 30.0

    static func maximumKg(liftedKg: Double, reps: Int) -> Double { liftedKg * (1 + Double(reps) / repsThatDoubleTheMaximum) }
}
