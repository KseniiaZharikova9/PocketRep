import Foundation
import Observation

@MainActor
protocol DiagnosticsConsentStoring {
    /// Nil until the user has answered.
    func load() -> Bool?
    func save(_ isAllowed: Bool)
}

@MainActor
struct DiagnosticsConsentStore: DiagnosticsConsentStoring {
    var defaults = UserDefaults.standard
    var version = PrivacyConstants.diagnosticsVersion

    /// A yes counts only for what was sent when it was given. A no stays a no.
    func load() -> Bool? {
        guard let isAllowed = defaults.object(forKey: StorageKeys.allowsDiagnostics) as? Bool else { return nil }
        let answered = defaults.object(forKey: StorageKeys.diagnosticsVersion) as? Int ?? PrivacyConstants.firstDiagnosticsVersion
        return isAllowed && answered < version ? nil : isAllowed
    }

    func save(_ isAllowed: Bool) {
        defaults.set(isAllowed, forKey: StorageKeys.allowsDiagnostics)
        defaults.set(version, forKey: StorageKeys.diagnosticsVersion)
    }
}

/// The one owner of the consent. The connection runs only after a yes, and only in countries where that is allowed.
@MainActor
@Observable
final class DiagnosticsService {
    /// Nil until the user has answered.
    private(set) var isAllowed: Bool?
    /// Nil until the App Store has told it. Nothing is asked or sent until then.
    private var country: String?
    private let connection: (any DiagnosticsConnecting)?
    private let store: any DiagnosticsConsentStoring
    private let countries: any StoreCountryReading

    /// - Parameter connection: nil when this build has nowhere to send to.
    init(connection: (any DiagnosticsConnecting)?, store: any DiagnosticsConsentStoring, countries: any StoreCountryReading) {
        self.connection = connection
        self.store = store
        self.countries = countries
        isAllowed = store.load()
        country = countries.lastKnown()
        if isRunning { connection?.start() }
    }

    var isAvailable: Bool {
        guard connection != nil, let country else { return false }
        return !PrivacyConstants.countriesWithoutDiagnostics.contains(country)
    }
    var needsAnswer: Bool { isAvailable && isAllowed == nil }
    private var isRunning: Bool { isAvailable && isAllowed == true }

    func answer(_ allows: Bool) {
        guard isAvailable, allows != isAllowed else { return }
        change {
            isAllowed = allows
            store.save(allows)
        }
    }

    /// The user may have moved to the App Store of another country since the last launch.
    func checkCountry() async {
        guard let found = await countries.current(), found != country else { return }
        change { country = found }
    }

    /// Starts or stops the connection only if the change makes a difference to it.
    private func change(_ apply: () -> Void) {
        let wasRunning = isRunning
        apply()
        guard isRunning != wasRunning else { return }
        if isRunning { connection?.start() } else { connection?.stop() }
    }
}
