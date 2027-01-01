import Foundation

/// The finished workouts of one month, and the day each of them belongs to.
struct HistoryMonth: Sendable {
    let grid: MonthGrid
    /// In the order of the log, newest first.
    let workouts: [WorkoutLog]
    private let firstWorkoutOfDay: [Date: WorkoutLog]
    private let calendar: Calendar

    /// - Parameter log: every finished workout, newest first.
    init(containing date: Date, log: [WorkoutLog], calendar: Calendar) {
        let month = calendar.dateInterval(of: .month, for: date)
        let workouts = log.filter { workout in month.map { $0.start <= workout.finishedAt && workout.finishedAt < $0.end } ?? false }
        grid = MonthGrid(containing: date, calendar: calendar)
        self.workouts = workouts
        self.calendar = calendar
        firstWorkoutOfDay = Dictionary(workouts.map { (calendar.startOfDay(for: $0.finishedAt), $0) }) { _, earlier in earlier }
    }

    func workout(on day: Date) -> WorkoutLog? { firstWorkoutOfDay[calendar.startOfDay(for: day)] }
}
