import Foundation
import Synchronization
@testable import PocketRep

/// The real calendar, which also counts how often it was asked.
final class CountingDays: DayCounting {
    private let calls = Mutex(0)
    var count: Int { calls.withLock { $0 } }

    func days(from start: Date, to end: Date) -> Int {
        calls.withLock { $0 += 1 }
        return CalendarDays().days(from: start, to: end)
    }

    func months(from start: Date, to end: Date) -> Int {
        calls.withLock { $0 += 1 }
        return CalendarDays().months(from: start, to: end)
    }
}
