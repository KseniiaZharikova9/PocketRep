import Foundation
import Testing
@testable import PocketRep

@MainActor
struct DiagnosticsConsentStoreTests {
    private let defaults: UserDefaults
    private let current = PrivacyConstants.diagnosticsVersion

    init() throws {
        let domain = UUID().uuidString
        defaults = try #require(UserDefaults(suiteName: domain))
        defaults.removePersistentDomain(forName: domain)
    }

    private func store(_ version: Int) -> DiagnosticsConsentStore { DiagnosticsConsentStore(defaults: defaults, version: version) }

    @Test(arguments: [true, false]) func anAnswerIsKept(answer: Bool) {
        #expect(store(current).load() == nil)
        store(current).save(answer)
        #expect(store(current).load() == answer)
    }

    @Test func aYesIsAskedAgainWhenMoreIsSent() {
        store(current).save(true)
        #expect(store(current + 1).load() == nil)
        store(current + 1).save(true)
        #expect(store(current + 1).load() == true)
    }

    @Test func aNoIsNotAskedAgain() {
        store(current).save(false)
        #expect(store(current + 1).load() == false)
    }

    /// The first builds saved the answer without a version.
    @Test func aYesWithoutAVersionBelongsToTheFirst() {
        defaults.set(true, forKey: StorageKeys.allowsDiagnostics)
        #expect(store(PrivacyConstants.firstDiagnosticsVersion).load() == true)
        #expect(store(PrivacyConstants.firstDiagnosticsVersion + 1).load() == nil)
    }
}
