import Foundation
import Observation

/// The languages of the app. Until the user chooses, a Russian phone gets Russian and every other phone English.
enum AppLanguage: String, CaseIterable, Sendable {
    case english = "en"
    case russian = "ru"

    /// The app's language with the region of the phone, so dates and numbers follow both.
    var locale: Locale {
        var components = Locale.Components(locale: .current)
        components.languageComponents = Locale.Language.Components(identifier: rawValue)
        return Locale(components: components)
    }

    /// - Parameter identifier: such as "ru" or "ru-RU".
    init?(identifier: String) {
        guard let code = Locale.Language(identifier: identifier).languageCode?.identifier else { return nil }
        self.init(rawValue: code)
    }
}

extension LocalizedStringResource {
    func string(in locale: Locale) -> String {
        var resource = self
        resource.locale = locale
        return String(localized: resource)
    }
}
