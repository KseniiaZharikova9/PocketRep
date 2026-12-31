/// How many repetitions the model expects with a load, and whether it is better than "the same as last time".
public struct AbilityPrediction: Sendable, Equatable {
    /// Until nothing more is possible. Not the number to plan.
    public let repsToLimit: Double
    /// True once the predictions have proved better than "the same as last time". The app only keeps and compares them.
    public let mayBeUsed: Bool
    /// How many earlier predictions could be compared with a result.
    public let comparedPredictions: Int

    public init(repsToLimit: Double, mayBeUsed: Bool, comparedPredictions: Int) {
        self.repsToLimit = repsToLimit
        self.mayBeUsed = mayBeUsed
        self.comparedPredictions = comparedPredictions
    }
}
