import Foundation
import OSLog
@testable import PocketRep

@MainActor
final class FakeRestAlerts: RestNotifying {
    private(set) var scheduled: Date?
    private(set) var wasAsked = false
    var neverAsked = true

    func shouldAsk() async -> Bool { neverAsked }
    func ask() async { (wasAsked, neverAsked) = (true, false) }
    func decline() { neverAsked = false }
    func schedule(at date: Date, exercise: LocalizedStringResource) { scheduled = date }
    func cancel() { scheduled = nil }
    func finishUpdating() async {}
}
