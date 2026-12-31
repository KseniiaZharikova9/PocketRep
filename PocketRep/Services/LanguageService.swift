import Foundation
import Observation

@MainActor
protocol LanguageStoring {
    /// Nil when the user never chose a language for this app.
    func load() -> String?
    func save(_ identifier: String)
}

/// Uses the value behind Settings > Apps > PocketRep > Language. With one shared value, the app and Settings always agree.
@MainActor
struct SystemLanguageStore: LanguageStoring {
    var defaults = UserDefaults.standard
    var domain = Bundle.main.bundleIdentifier ?? ""

    /// Reads only the app's own value. The plain key would also return the languages of the phone.
    func load() -> String? { (defaults.persistentDomain(forName: domain)?[StorageKeys.appLanguages] as? [String])?.first }
    func save(_ identifier: String) { defaults.set([identifier], forKey: StorageKeys.appLanguages) }
}

/// The one owner of the language.
@MainActor
@Observable
final class LanguageService {
    private(set) var current: AppLanguage
    private let store: any LanguageStoring

    init(store: any LanguageStoring) {
        self.store = store
        current = store.load().flatMap(AppLanguage.init(identifier:)) ?? .english
        // Settings should show what the app shows.
        store.save(current.rawValue)
    }

    var locale: Locale { current.locale }

    func select(_ language: AppLanguage) {
        guard language != current else { return }
        current = language
        store.save(language.rawValue)
    }
}
