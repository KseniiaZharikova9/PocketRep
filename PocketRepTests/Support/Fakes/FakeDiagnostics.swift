@testable import PocketRep

@MainActor
final class FakeConnection: DiagnosticsConnecting {
    enum Call { case start, stop }
    private(set) var calls: [Call] = []
    func start() { calls.append(.start) }
    func stop() { calls.append(.stop) }
}

@MainActor
final class FakeConsentStore: DiagnosticsConsentStoring {
    private(set) var saved: Bool?
    init(_ saved: Bool? = nil) { self.saved = saved }
    func load() -> Bool? { saved }
    func save(_ isAllowed: Bool) { saved = isAllowed }
}

@MainActor
struct FakeStoreCountry: StoreCountryReading {
    private static let withDiagnostics = "GEO"
    private let before: String?
    private let now: String?

    init(_ country: String? = withDiagnostics) { self.init(country, now: country) }

    init(_ before: String?, now: String?) {
        self.before = before
        self.now = now
    }

    func lastKnown() -> String? { before }
    func current() async -> String? { now }
}
