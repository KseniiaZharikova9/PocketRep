import Synchronization
@testable import PocketRep

/// Remembers what was logged.
final class RecordingLogger: AppLogger {
    private let log = Mutex<(events: [AppEvent], problems: [AppProblem], work: [AppWork])>(([], [], []))

    var events: [AppEvent] { log.withLock { $0.events } }
    var problems: [AppProblem] { log.withLock { $0.problems } }
    var work: [AppWork] { log.withLock { $0.work } }

    func record(_ event: AppEvent) { log.withLock { $0.events.append(event) } }
    func report(_ problem: AppProblem, cause: any Error) { log.withLock { $0.problems.append(problem) } }
    func measure(_ work: AppWork, took duration: Duration) { log.withLock { $0.work.append(work) } }
}

extension AppLogger where Self == RecordingLogger {
    /// For tests that do not look at the log.
    static var test: RecordingLogger { RecordingLogger() }
}
