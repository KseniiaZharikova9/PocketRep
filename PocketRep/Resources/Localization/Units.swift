import Foundation

/// Numbers, with or without their unit, in the language of the app.
enum Units {
    private static let maximumFractionDigits = 2

    static func number(_ value: Int, locale: Locale) -> String { value.formatted(.number.locale(locale)) }
    private static let maximumFractionDigitsOfPounds = 1

    /// - Parameter kilograms: what is saved. The text has the unit the user chose.
    static func weight(_ kilograms: Double, locale: Locale, isSpoken: Bool = false) -> String {
        switch locale.weightUnit {
        case .kilograms: format(kilograms, UnitMass.kilograms, locale, isSpoken: isSpoken)
        case .pounds:
            format(
                WeightUnit.pounds.value(ofKilograms: kilograms), UnitMass.pounds, locale, isSpoken: isSpoken,
                fractionDigits: maximumFractionDigitsOfPounds)
        }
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

    private static func format<U: Dimension>(
        _ value: Double, _ unit: U, _ locale: Locale, isSpoken: Bool = false, fractionDigits: Int = maximumFractionDigits
    ) -> String {
        let style = Measurement<U>.FormatStyle(
            width: isSpoken ? .wide : .abbreviated, locale: locale, usage: .asProvided,
            numberFormatStyle: .number.precision(.fractionLength(0...fractionDigits)).locale(locale)
        )
        return Measurement(value: value, unit: unit).formatted(style)
    }
}

extension Locale {
    /// Every text with a weight already gets the locale of the app, so the unit travels with it.
    /// Only an explicit choice counts: the region alone would turn English into pounds.
    var weightUnit: WeightUnit { Components(locale: self).measurementSystem == .us ? .pounds : .kilograms }

    func with(_ unit: WeightUnit) -> Locale {
        guard unit != weightUnit else { return self }
        var components = Components(locale: self)
        components.measurementSystem = unit == .pounds ? .us : .metric
        return Locale(components: components)
    }
}
