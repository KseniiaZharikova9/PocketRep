import Foundation

/// Numbers, with or without their unit, in the language of the app.
enum Units {
    private static let maximumFractionDigits = 2

    static func number(_ value: Int, locale: Locale) -> String { value.formatted(.number.locale(locale)) }
    /// Without a separator for thousands.
    static func year(_ value: Int, locale: Locale) -> String { value.formatted(.number.grouping(.never).locale(locale)) }
    static func kilograms(_ value: Double, locale: Locale, isSpoken: Bool = false) -> String {
        format(value, UnitMass.kilograms, locale, isSpoken: isSpoken)
    }
    static func centimeters(_ value: Double, locale: Locale) -> String {
        format(value, UnitLength.centimeters, locale)
    }
    static func seconds(_ value: Int, locale: Locale, isSpoken: Bool = false) -> String {
        format(Double(value), UnitDuration.seconds, locale, isSpoken: isSpoken)
    }
    static func minutes(_ value: Int, locale: Locale) -> String {
        format(Double(value), UnitDuration.minutes, locale)
    }

    /// Always with one decimal, like the display of a treadmill.
    static func speed(_ kilometersPerHour: Double, locale: Locale) -> String {
        Measurement(value: kilometersPerHour, unit: UnitSpeed.kilometersPerHour)
            .formatted(
                .measurement(
                    width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)).locale(locale)
                ).locale(locale))
    }

    private static func format<U: Dimension>(_ value: Double, _ unit: U, _ locale: Locale, isSpoken: Bool = false) -> String {
        let style = Measurement<U>.FormatStyle(
            width: isSpoken ? .wide : .abbreviated, locale: locale, usage: .asProvided,
            numberFormatStyle: .number.precision(.fractionLength(0...maximumFractionDigits)).locale(locale)
        )
        return Measurement(value: value, unit: unit).formatted(style)
    }
}
