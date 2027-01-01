import OSLog

/// Writes to the log of the phone. It is read with Console on a connected Mac and is never sent.
struct ConsoleLogger: AppLogger {
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "PocketRep", category: "app")

    func record(_ event: AppEvent) { logger.info("\(event.name, privacy: .public) \(event.details, privacy: .public)") }

    /// The full error is hidden, because it can contain saved values.
    func report(_ problem: AppProblem, cause: any Error) {
        logger.error(
            "\(problem.name, privacy: .public) \(problem.details, privacy: .public) \(ErrorCode(cause), privacy: .public): \(cause, privacy: .private)"
        )
    }

    func measure(_ work: AppWork, took duration: Duration) {
        logger.info("\(work.rawValue, privacy: .public) took \(duration, privacy: .public)")
    }
}
