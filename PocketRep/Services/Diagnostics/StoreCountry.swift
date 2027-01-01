import Foundation
import StoreKit

/// The country of the user's App Store, as a code of three letters such as "KAZ".
@MainActor
protocol StoreCountryReading {
    /// From an earlier launch. Nil at the first one.
    func lastKnown() -> String?
    /// Nil when the App Store does not say.
    func current() async -> String?
}

/// Remembers the country, so that the next launch knows it at once. It stays on the phone.
@MainActor
struct AppStoreCountry: StoreCountryReading {
    var defaults = UserDefaults.standard

    func lastKnown() -> String? { defaults.string(forKey: StorageKeys.storeCountry) }

    func current() async -> String? {
        guard let country = await Storefront.current?.countryCode else { return nil }
        defaults.set(country, forKey: StorageKeys.storeCountry)
        return country
    }
}
