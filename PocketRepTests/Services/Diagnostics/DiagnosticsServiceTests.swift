import Testing
@testable import PocketRep

@MainActor
struct DiagnosticsServiceTests {
    @Test func nothingStartsBeforeAnAnswer() {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store)
        #expect(service.needsAnswer)
        #expect(connection.calls.isEmpty)
        #expect(store.saved == nil)
    }

    @Test func aYesStartsNowAndAtTheNextLaunch() {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store)
        service.answer(true)
        service.answer(true)
        #expect(connection.calls == [.start])
        #expect(!service.needsAnswer)

        let next = FakeConnection()
        #expect(!DiagnosticsService(connection: next, store: store).needsAnswer)
        #expect(next.calls == [.start])
    }

    @Test func aNoIsRememberedAndStartsNothing() {
        let connection = FakeConnection(), store = FakeConsentStore()
        DiagnosticsService(connection: connection, store: store).answer(false)
        #expect(!DiagnosticsService(connection: connection, store: store).needsAnswer)
        #expect(connection.calls.isEmpty)
    }

    @Test func theConsentCanBeWithdrawn() {
        let connection = FakeConnection(), store = FakeConsentStore(true)
        DiagnosticsService(connection: connection, store: store).answer(false)
        #expect(connection.calls == [.start, .stop])
        #expect(store.saved == false)
    }

    @Test func aYesAfterANoStartsAgain() {
        let connection = FakeConnection(), store = FakeConsentStore()
        let service = DiagnosticsService(connection: connection, store: store)
        for answer in [true, false, true] { service.answer(answer) }
        #expect(connection.calls == [.start, .stop, .start])
        #expect(store.saved == true)
    }

    @Test func aBuildWithoutAnAddressNeverAsks() {
        let store = FakeConsentStore()
        let service = DiagnosticsService(connection: nil, store: store)
        #expect(!service.needsAnswer && !service.isAvailable)
        service.answer(true)
        #expect(store.saved == nil)
    }
}
