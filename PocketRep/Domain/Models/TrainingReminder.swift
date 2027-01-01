import Foundation

/// Numbered like the weekdays of `Calendar`.
enum Weekday: Int, Codable, CaseIterable, Sendable {
    case sunday = 1
    case monday, tuesday, wednesday, thursday, friday, saturday

    /// Starts with the first day of the week where the user lives.
    static func inOrder(of calendar: Calendar) -> [Weekday] {
        let start = allCases.firstIndex { $0.rawValue == calendar.firstWeekday } ?? 0
        return Array(allCases[start...] + allCases[..<start])
    }
}

/// When the user wants to train. The order of the workouts does not depend on it, so a missed day moves nothing.
struct TrainingReminder: Codable, Equatable, Sendable {
    private static let usualHour = 18

    var days: Set<Weekday> = []
    var isOn = false
    var hour = Self.usualHour
    var minute = 0

    /// The next chosen day, today included unless the user has trained already. Nil without chosen days.
    func nextDay(from now: Date, hasTrainedToday: Bool, calendar: Calendar) -> Weekday? {
        let all = Weekday.allCases, today = calendar.component(.weekday, from: now) - 1
        return all.indices.lazy.map { all[(today + $0 + (hasTrainedToday ? 1 : 0)) % all.count] }.first(where: days.contains)
    }
}
