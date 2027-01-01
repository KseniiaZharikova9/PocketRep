/// The log of the app. It takes a closed list of events and problems and no free text, so personal data cannot get into it by accident.
protocol AppLogger: Sendable {
    /// Something the user did or saw.
    func record(_ event: AppEvent)
    /// Something that went wrong.
    func report(_ problem: AppProblem, cause: any Error)
    /// How long a piece of work took.
    func measure(_ work: AppWork, took duration: Duration)
}

extension AppLogger {
    /// Does the work and logs how long it took, also when it fails.
    func measuring<Value, Failure: Error>(
        _ work: AppWork, isolation: isolated (any Actor)? = #isolation, _ body: () async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        let start = ContinuousClock.now
        defer { measure(work, took: start.duration(to: .now)) }
        return try await body()
    }
}
