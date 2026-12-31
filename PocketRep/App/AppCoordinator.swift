import Observation

@MainActor
@Observable
final class AppCoordinator {
    typealias StoreFactory = @Sendable () async throws -> any TrainingRepository

    enum Phase: Equatable {
        case loading
        case storageUnavailable
        case onboarding
        case ready(TrainingPlan)
    }

    private(set) var phase = Phase.loading
    /// True while the plan before this one can be brought back from the screen for a new plan.
    private(set) var canBringBack = false
    var error: AppError?

    private let openStore: StoreFactory
    private let canRun: @Sendable (TrainingPlan, [WorkoutLog]) -> Bool
    private let logger: any AppLogger
    private(set) var repository: (any TrainingRepository)?
    private var starting: Task<Void, Never>?

    /// - Parameter canRun: false for a plan this version would have to change first.
    init(openStore: @escaping StoreFactory, canRun: @escaping @Sendable (TrainingPlan, [WorkoutLog]) -> Bool, logger: any AppLogger) {
        self.openStore = openStore
        self.canRun = canRun
        self.logger = logger
    }

    /// Everyone who asks while the store opens waits for the same start.
    func start() async {
        guard phase == .loading else { return }
        let task = starting ?? Task { await open() }
        starting = task
        await task.value
        starting = nil
    }

    private func open() async {
        do {
            let repository = try await logger.measuring(.openingStorage) { try await openStore() }
            self.repository = repository
            await loadPlan(from: repository)
        } catch {
            logger.report(.storageNotOpened, cause: error)
            phase = .storageUnavailable
        }
    }

    /// Opens the store again. The saved data is never removed to make this work.
    func retry() async {
        guard phase == .storageUnavailable else { return }
        phase = .loading
        await start()
    }

    func accept(_ plan: TrainingPlan) async {
        var plan = plan
        do {
            let repository = try openedStore()
            // Never reuses a block number, so old workouts do not count for the new plan.
            let lastBlock = try await repository.workouts().map(\.position.block).max() ?? 0
            plan.block = lastBlock + 1
            try await repository.save(plan)
            logger.record(.planCreated)
        } catch {
            report(.planNotSaved, cause: error)
        }
        phase = .ready(plan)
    }

    /// The plan is set aside, not deleted.
    func startOver() async {
        do {
            let repository = try openedStore()
            try await repository.startOver()
            logger.record(.planSetAside)
            await showOnboarding(repository)
        } catch {
            report(.planNotSetAside, cause: error)
        }
    }

    func bringBack() async {
        do {
            phase = .ready(try await openedStore().bringBackPreviousPlan())
            logger.record(.planBroughtBack)
        } catch {
            report(.planNotBroughtBack, cause: error)
        }
    }

    private func showOnboarding(_ repository: any TrainingRepository) async {
        do {
            canBringBack =
                if let previousPlan = try await repository.loadPreviousPlan() { canRun(previousPlan, try await repository.workouts()) } else
                { false }
        } catch {
            logger.report(.earlierPlanUnreadable, cause: error)
            canBringBack = false
        }
        phase = .onboarding
    }

    private func loadPlan(from repository: any TrainingRepository) async {
        do {
            if let plan = try await repository.load() { phase = .ready(plan) } else { await showOnboarding(repository) }
        } catch {
            report(.savedPlanUnreadable, cause: error)
            await showOnboarding(repository)
        }
    }

    private struct StoreNotOpen: Error {}

    private func openedStore() throws -> any TrainingRepository {
        guard let repository else { throw StoreNotOpen() }
        return repository
    }

    private func report(_ error: AppError, cause: any Error) {
        logger.report(error.problem, cause: cause)
        self.error = error
    }
}
