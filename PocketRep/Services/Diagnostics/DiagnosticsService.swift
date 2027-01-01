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

/// The one owner of the consent. The connection runs only after a yes.
@MainActor
@Observable
final class DiagnosticsService {
    /// Nil until the user has answered.
    private(set) var isAllowed: Bool?
    private let connection: (any DiagnosticsConnecting)?
    private let store: any DiagnosticsConsentStoring

    /// - Parameter connection: nil when this build has nowhere to send to.
    init(connection: (any DiagnosticsConnecting)?, store: any DiagnosticsConsentStoring) {
        self.connection = connection
        self.store = store
        isAllowed = store.load()
        if isAllowed == true { connection?.start() }
    }

    var isAvailable: Bool { connection != nil }
    var needsAnswer: Bool { isAvailable && isAllowed == nil }

    func answer(_ allows: Bool) {
        guard let connection, allows != isAllowed else { return }
        let wasRunning = isAllowed == true
        isAllowed = allows
        store.save(allows)
        if allows { connection.start() } else if wasRunning { connection.stop() }
    }
}
