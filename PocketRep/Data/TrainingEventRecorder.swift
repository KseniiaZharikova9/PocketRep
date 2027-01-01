import Foundation

/// Keeps the log of decisions. A failure is only logged, because nothing the user sees depends on it.
@MainActor
final class TrainingEventRecorder {
    private let repository: any EventStoring
    private let logger: any AppLogger
    private let now: () -> Date

    init(repository: any EventStoring, logger: any AppLogger, now: @escaping () -> Date) {
        self.repository = repository
        self.logger = logger
        self.now = now
    }

    func note(_ kind: TrainingEvent.Kind) async {
        logger.record(kind.appEvent)
        do {
            try await repository.add(TrainingEvent(date: now(), kind: kind))
        } catch {
            logger.report(.eventNotSaved, cause: error)
        }
    }
}
