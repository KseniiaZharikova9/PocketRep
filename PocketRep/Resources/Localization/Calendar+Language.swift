import Foundation

extension Calendar {
    /// The calendar of the phone with the names and the first day of the week of the chosen language.
    static func current(in locale: Locale) -> Calendar {
        var calendar = Calendar.current
        calendar.locale = locale
        return calendar
    }
}
