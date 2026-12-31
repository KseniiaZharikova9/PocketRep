import Foundation

/// One set in words, such as 8 kg per hand × 10 reps.
struct SetText {
    let load: LoadType
    let isTimed: Bool
    let locale: Locale

    init(load: LoadType, isTimed: Bool, locale: Locale) { (self.load, self.isTimed, self.locale) = (load, isTimed, locale) }
    init(_ exercise: Exercise, locale: Locale) { self.init(load: exercise.load, isTimed: exercise.isTimed, locale: locale) }

    /// The warm-up has no number.
    static func name(number: Int, isWarmUp: Bool) -> LocalizedStringResource { isWarmUp ? .setWarmUp : .workoutSet(number: number) }

    func line(count: Int, weightKg: Double?) -> String {
        guard let weight = weight(weightKg, isSpoken: false) else { return repetitions(count, isSpoken: false) }
        return LocalizedStringResource.setLine(weight: weight, count: repetitions(count, isSpoken: false)).string(in: locale)
    }

    /// With the units in full words, for VoiceOver.
    func spoken(count: Int, weightKg: Double?) -> String {
        guard let weight = weight(weightKg, isSpoken: true) else { return repetitions(count, isSpoken: true) }
        return LocalizedStringResource.setSpoken(weight: weight, count: repetitions(count, isSpoken: true)).string(in: locale)
    }

    func weight(_ weightKg: Double) -> String { weight(weightKg, isSpoken: false) ?? "" }
    func line(_ set: SetLog) -> String { line(count: set.count, weightKg: set.weightKg) }
    func spoken(_ set: SetLog) -> String { spoken(count: set.count, weightKg: set.weightKg) }

    /// The shortest form, for several sets in one line.
    func list(_ sets: [SetLog]) -> String {
        sets.map { set in
            let count = isTimed ? Units.seconds(set.count, locale: locale) : Units.number(set.count, locale: locale)
            guard set.weightKg != nil else { return count }
            return LocalizedStringResource.workoutSetSummary(weight: LoadText(load: load, locale: locale).value(set.weightKg), count: count)
                .string(in: locale)
        }
        .formatted(.list(type: .and, width: .narrow).locale(locale))
    }

    private func repetitions(_ count: Int, isSpoken: Bool) -> String {
        isTimed ? Units.seconds(count, locale: locale, isSpoken: isSpoken) : LocalizedStringResource.setReps(reps: count).string(in: locale)
    }

    private func weight(_ weightKg: Double?, isSpoken: Bool) -> String? {
        guard let weightKg else { return nil }
        let entry = load.rules.entry
        if weightKg == 0 {
            let words: LocalizedStringResource =
                switch entry {
                case .perSide: .setEmptyMachine
                case .help: .setNoHelp
                case .perHand, .total, .none: .setNoWeight
                }
            return words.string(in: locale)
        }
        let kilograms = Units.kilograms(
            entry == .perSide ? weightKg / LoadRules.numberOfLoadedSides : weightKg, locale: locale, isSpoken: isSpoken)
        return switch entry {
        case .perHand: LocalizedStringResource.setWeightPerHand(weight: kilograms).string(in: locale)
        case .perSide: LocalizedStringResource.setWeightPerSide(weight: kilograms).string(in: locale)
        case .help: LocalizedStringResource.setWeightHelp(weight: kilograms).string(in: locale)
        case .total, .none: kilograms
        }
    }
}
