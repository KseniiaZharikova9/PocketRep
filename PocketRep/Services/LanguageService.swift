import Foundation
import Observation

@MainActor
protocol LanguageStoring {
    /// Nil when the user never chose a language for this app.
    func load() -> String?
    /// The first language of the phone.
    func loadPhoneLanguage() -> String?
    func save(_ identifier: String)
}

/// Uses the value behind Settings > Apps > PocketRep > Language. With one shared value, the app and Settings always agree.
@MainActor
struct SystemLanguageStore: LanguageStoring {
    var defaults = UserDefaults.standard
    var domain = Bundle.main.bundleIdentifier ?? ""

    /// Reads only the app's own value. The plain key would also return the languages of the phone.
    func load() -> String? { (defaults.persistentDomain(forName: domain)?[StorageKeys.appLanguages] as? [String])?.first }
    /// The same key without a choice for this app returns the list of the phone.
    func loadPhoneLanguage() -> String? { defaults.stringArray(forKey: StorageKeys.appLanguages)?.first }
    func save(_ identifier: String) { defaults.set([identifier], forKey: StorageKeys.appLanguages) }
}

@MainActor
protocol WeightUnitStoring {
    func load() -> WeightUnit
    func save(_ unit: WeightUnit)
}

/// Until the user chooses, the region of the phone decides.
@MainActor
struct WeightUnitStore: WeightUnitStoring {
    var defaults = UserDefaults.standard

    func load() -> WeightUnit {
        defaults.string(forKey: StorageKeys.weightUnit).flatMap(WeightUnit.init(rawValue:))
            ?? (Locale.current.measurementSystem == .us ? .pounds : .kilograms)
    }

    func save(_ unit: WeightUnit) { defaults.set(unit.rawValue, forKey: StorageKeys.weightUnit) }
}

/// The one owner of the language and the unit of weights. Both are part of the locale every text gets.
@MainActor
@Observable
final class LanguageService {
    private(set) var current: AppLanguage
    private(set) var weightUnit: WeightUnit
    private let store: any LanguageStoring
    private let units: (any WeightUnitStoring)?

    /// - Parameter units: nil for kilograms that are never saved.
    init(store: any LanguageStoring, units: (any WeightUnitStoring)? = nil) {
        self.store = store
        self.units = units
        weightUnit = units?.load() ?? .kilograms
        current = (store.load() ?? store.loadPhoneLanguage()).flatMap(AppLanguage.init(identifier:)) ?? .english
        // Settings should show what the app shows.
        store.save(current.rawValue)
    }

    var locale: Locale { current.locale.with(weightUnit) }

    func select(_ language: AppLanguage) {
        guard language != current else { return }
        current = language
        store.save(language.rawValue)
    }

    func select(_ unit: WeightUnit) {
        guard unit != weightUnit else { return }
        weightUnit = unit
        units?.save(unit)
    }
}
