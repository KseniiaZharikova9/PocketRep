import Foundation
@testable import PocketRep

extension CatalogText {
    /// The texts of the app itself.
    static func app(_ language: AppLanguage, locale: Locale? = nil) -> CatalogText {
        CatalogText(language: language.rawValue, locale: locale ?? language.locale, bundle: .main)
    }

    /// The part of a text that does not depend on its values.
    func opening(of resource: LocalizedStringResource) throws -> String { try parts(of: resource).first ?? "" }

    /// The unit as the system writes it, such as in "22.5 kg".
    func symbol(_ unit: Unit) -> String {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        return formatter.string(from: unit)
    }
}
