/// Lengths of time that never change. Whole days are counted with `Calendar`, never with seconds.
enum TimeConstants {
    static let secondsPerMinute = 60
    static let secondsPerHour = 3600.0
    static let secondsPerDay = 24 * secondsPerHour
    static let daysPerWeek = 7
}
