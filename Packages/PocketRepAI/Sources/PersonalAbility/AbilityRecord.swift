import Foundation

/// One set of one exercise on one day, with what is known about how close it was to the limit.
public struct AbilityRecord: Sendable, Equatable {
    /// The exercise together with the machine. Numbers of two machines are not comparable, so a new machine is a new series.
    public let series: String
    public let date: Date
    /// The kilograms that were moved. With an assisting machine: the body weight without the help.
    public let load: Double
    public let reps: Int
    public let plannedReps: Int
    /// How many more repetitions were possible, up to three. Nil when it was more or is not known.
    public let repsInReserve: Int?
    /// The planned repetitions were not possible.
    public let isFailed: Bool
    public let isEasyWeek: Bool

    public init(
        series: String, date: Date, load: Double, reps: Int, plannedReps: Int, repsInReserve: Int?, isFailed: Bool = false,
        isEasyWeek: Bool = false
    ) {
        self.series = series
        self.date = date
        self.load = load
        self.reps = reps
        self.plannedReps = plannedReps
        self.repsInReserve = repsInReserve
        self.isFailed = isFailed
        self.isEasyWeek = isEasyWeek
    }
}
