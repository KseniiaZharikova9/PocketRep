import MovementChoice
import Synchronization

/// Connects the trained model of the package with the types of the app. The file is read once, away from the main actor.
/// Until then, and if it cannot be read, there are no scores and the rules decide alone.
final class MovementModelAdapter: MovementScoring {
    private enum State {
        case notLoaded
        case loading(Task<Void, Never>)
        case loaded(MovementModel)
    }

    private let state = Mutex(State.notLoaded)
    private let makeModel: @Sendable () throws -> MovementModel
    private let logger: any AppLogger

    init(logger: any AppLogger, makeModel: @escaping @Sendable () throws -> MovementModel = { try MovementModel() }) {
        self.logger = logger
        self.makeModel = makeModel
    }

    /// The start of the app and a new plan can ask at the same time. Both wait for the same reading of the file.
    @concurrent func load() async {
        let loading: Task<Void, Never>? = state.withLock { state in
            switch state {
            case .loaded: return nil
            case .loading(let task): return task
            case .notLoaded:
                let task = Task { readModel() }
                state = .loading(task)
                return task
            }
        }
        await loading?.value
    }

    /// After a failure the next call tries again.
    private func readModel() {
        do {
            let model = try makeModel()
            state.withLock { $0 = .loaded(model) }
        } catch {
            state.withLock { $0 = .notLoaded }
            logger.report(.movementModelUnavailable, cause: error)
        }
    }

    private var model: MovementModel? {
        state.withLock { state in
            guard case .loaded(let model) = state else { return nil }
            return model
        }
    }

    func movement(of exercise: Exercise.ID) -> MovementName? { model?.movement(of: exercise) }

    func scores(for person: UserProfile, movements: Set<MovementName>, placesLeft: [MuscleGroup: Int]) -> [MovementName: Double]? {
        let places = Dictionary(placesLeft.map { ($0.key.nameInModel, $0.value) }, uniquingKeysWith: +)
        return model?.scores(for: WorkoutInput(person: TrainedPerson(person), movements: movements, placesLeft: places))
    }
}

private extension MuscleGroup {
    /// The model counts the inner thigh with the back of the leg.
    var nameInModel: String { self == .adductors ? MuscleGroup.posteriorChain.rawValue : rawValue }
}

private extension TrainedPerson {
    init(_ profile: UserProfile) {
        let sex: Sex =
            switch profile.sex {
            case .male: .male
            case .female: .female
            }
        self.init(sex: sex, age: profile.age, isTrained: profile.experience > .beginner)
    }
}
