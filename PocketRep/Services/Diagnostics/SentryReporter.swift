@preconcurrency import SentrySwift

/// Sends the log to Sentry. Without the user's consent Sentry is not running, and nothing is kept or sent.
struct SentryReporter: AppLogger {
    private static let category = "app"

    /// A log line, a counter, and a crumb that a later crash report shows.
    func record(_ event: AppEvent) {
        guard SentrySDK.isEnabled else { return }
        SentrySDK.logger.info(event.name, attributes: event.details)
        SentrySDK.metrics.count(event.name, value: 1, options: SentryMetricOptions(attributes: event.details))
        let crumb = Breadcrumb(level: .info, category: Self.category)
        crumb.message = event.name
        for (key, value) in event.details { crumb.setData(value: value, key: key) }
        SentrySDK.addBreadcrumb(crumb)
    }

    func report(_ problem: AppProblem, cause: any Error) {
        guard SentrySDK.isEnabled else { return }
        let code = ErrorCode(cause).description
        let details = problem.details.merging(["cause": code]) { own, _ in own }
        SentrySDK.logger.error(problem.name, attributes: details)
        let event = Event(level: .error)
        event.message = SentryMessage(formatted: problem.name)
        event.tags = details
        event.fingerprint = [problem.name, code]
        SentrySDK.capture(event: event)
    }

    func measure(_ work: AppWork, took duration: Duration) {
        guard SentrySDK.isEnabled else { return }
        SentrySDK.metrics.distribution(
            work.rawValue, value: duration / .milliseconds(1), options: SentryMetricOptions(unit: .millisecond))
    }
}
