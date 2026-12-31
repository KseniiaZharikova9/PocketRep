import Foundation

/// Counts whole calendar days and months. Slow for a calendar, so nobody asks without a reason.
protocol DayCounting: Sendable {
    func days(from start: Date, to end: Date) -> Int
    func months(from start: Date, to end: Date) -> Int
}

struct CalendarDays: DayCounting {
    var calendar = Calendar.current

    func days(from start: Date, to end: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }

    func months(from start: Date, to end: Date) -> Int {
        calendar.dateComponents([.month], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).month ?? 0
    }
}
