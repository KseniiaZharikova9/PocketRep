/// Passes everything on to several logs.
struct CombinedLogger: AppLogger {
    let loggers: [any AppLogger]

    func record(_ event: AppEvent) { loggers.forEach { $0.record(event) } }
    func report(_ problem: AppProblem, cause: any Error) { loggers.forEach { $0.report(problem, cause: cause) } }
    func measure(_ work: AppWork, took duration: Duration) { loggers.forEach { $0.measure(work, took: duration) } }
}
