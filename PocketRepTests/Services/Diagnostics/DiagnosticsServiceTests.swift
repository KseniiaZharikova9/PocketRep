import Testing
@testable import PocketRep

@MainActor
struct DiagnosticsServiceTests {
    @Test func nothingStartsBeforeAnAnswer() {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry())
        #expect(service.needsAnswer)
        #expect(connection.calls.isEmpty)
        #expect(store.saved == nil)
    }

    @Test func aYesStartsNowAndAtTheNextLaunch() {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry())
        service.answer(true)
        service.answer(true)
        #expect(connection.calls == [.start])
        #expect(!service.needsAnswer)

        let next = FakeConnection()
        #expect(!DiagnosticsService(connection: next, store: store, countries: FakeStoreCountry()).needsAnswer)
        #expect(next.calls == [.start])
    }

    @Test func aNoIsRememberedAndStartsNothing() {
        let connection = FakeConnection(), store = FakeConsentStore()
        DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry()).answer(false)
        #expect(!DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry()).needsAnswer)
        #expect(connection.calls.isEmpty)
    }

    @Test func theConsentCanBeWithdrawn() {
        let connection = FakeConnection(), store = FakeConsentStore(true)
        DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry()).answer(false)
        #expect(connection.calls == [.start, .stop])
        #expect(store.saved == false)
    }

    @Test func aYesAfterANoStartsAgain() {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry())
        for answer in [true, false, true] { service.answer(answer) }
        #expect(connection.calls == [.start, .stop, .start])
        #expect(store.saved == true)
    }

    @Test func aBuildWithoutAnAddressNeverAsks() {
        let store = FakeConsentStore()
        let service = DiagnosticsService(connection: nil, store: store, countries: FakeStoreCountry())
        #expect(!service.needsAnswer && !service.isAvailable)
        service.answer(true)
        #expect(store.saved == nil)
    }

    @Test func nothingIsAskedOrSentUntilTheCountryIsKnown() async {
        let connection = FakeConnection()
        let silent = DiagnosticsService(connection: connection, store: FakeConsentStore(true), countries: FakeStoreCountry(nil, now: nil))
        await silent.checkCountry()
        #expect(!silent.isAvailable && connection.calls.isEmpty)

        let first = DiagnosticsService(connection: connection, store: FakeConsentStore(), countries: FakeStoreCountry(nil, now: "GEO"))
        #expect(!first.needsAnswer)
        await first.checkCountry()
        #expect(first.needsAnswer && connection.calls.isEmpty)
    }

    @Test(arguments: PrivacyConstants.countriesWithoutDiagnostics)
    func someCountriesAreNeverAskedAndSendNothing(country: String) async {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry(country))
        await service.checkCountry()
        service.answer(true)
        #expect(!service.needsAnswer && !service.isAvailable)
        #expect(store.saved == nil && connection.calls.isEmpty)
    }

    @Test(arguments: PrivacyConstants.countriesWithoutDiagnostics)
    func movingToAnotherCountryStopsAndStarts(country: String) async {
        let connection = FakeConnection(), store = FakeConsentStore(true)
        await DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry("GEO", now: country)).checkCountry()
        #expect(connection.calls == [.start, .stop])
        await DiagnosticsService(connection: connection, store: store, countries: FakeStoreCountry(country, now: "GEO")).checkCountry()
        #expect(connection.calls == [.start, .stop, .start])
        #expect(store.saved == true)
    }
}
