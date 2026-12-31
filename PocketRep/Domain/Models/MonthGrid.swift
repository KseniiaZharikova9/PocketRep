import Foundation

/// The days of one month in rows of seven, starting on the first weekday of the calendar.
struct MonthGrid: Sendable {
    let start: Date
    /// Nil fills the row before the first day.
    let days: [Date?]

    init(containing date: Date, calendar: Calendar) {
        start = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let count = calendar.range(of: .day, in: .month, for: start)?.count ?? 0
        let week = calendar.weekdaySymbols.count
        let empty = (calendar.component(.weekday, from: start) - calendar.firstWeekday + week) % week
        days = Array(repeating: nil, count: empty) + (0..<count).map { [start] in calendar.date(byAdding: .day, value: $0, to: start) }
    }
}
