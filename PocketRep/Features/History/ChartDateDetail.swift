import Foundation

/// How much of a date the labels under a chart need, so that two years cannot be mixed up.
enum ChartDateDetail {
    case dayAndMonth, dayMonthAndYear, monthAndYear

    /// - Parameters:
    ///   - first: the earliest date of the chart.
    init(from first: Date, to last: Date, calendar: Calendar) {
        let years = calendar.dateComponents([.year], from: first, to: last).year ?? 0
        if years >= 1 {
            self = .monthAndYear
        } else {
            self = calendar.isDate(first, equalTo: last, toGranularity: .year) ? .dayAndMonth : .dayMonthAndYear
        }
    }

    var format: Date.FormatStyle {
        switch self {
        case .dayAndMonth: .dateTime.day().month()
        case .dayMonthAndYear: .dateTime.day().month().year()
        case .monthAndYear: .dateTime.month().year()
        }
    }

    /// One chosen workout always has its day.
    var formatOfOneDay: Date.FormatStyle {
        switch self {
        case .dayAndMonth: .dateTime.day().month()
        case .dayMonthAndYear, .monthAndYear: .dateTime.day().month().year()
        }
    }
}
