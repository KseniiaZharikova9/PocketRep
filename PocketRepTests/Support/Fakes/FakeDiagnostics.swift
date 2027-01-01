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
