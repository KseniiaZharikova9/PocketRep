/// Fixed numbers of the model. Those that were chosen on training logs are in `PersonalAbilityModel.Settings`.
enum PredictionConstants {
    static let secondsPerDay = 86_400.0
    static let daysPerWeek = 7.0
    /// A pause counts as a share of this many weeks, and no pause counts more.
    static let longestPauseInWeeks = 8.0
    /// Repetitions above the plan count as a share of this.
    static let repsAbovePlanPerUnit = 3.0
    /// Epley's formula: strength = load × (1 + repetitions / 30).
    static let epleyRepsPerDoubledLoad = 30.0
    static let mostPredictedReps = 30.0
    static let knownRepsInReserve = 0...3
}
