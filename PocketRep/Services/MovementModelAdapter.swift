import MovementChoice
import OSLog
import Synchronization

/// Connects the trained model of the package with the types of the app. The file is read once, away from the main actor.
/// Until then, and if it cannot be read, there are no scores and the rules decide alone.
final class MovementModelAdapter: MovementScoring {
    private let model = Mutex<MovementModel?>(nil)
    private let makeModel: @Sendable () throws -> MovementModel
    private let logger: Logger

    init(logger: Logger, makeModel: @escaping @Sendable () throws -> MovementModel = { try MovementModel() }) {
        self.logger = logger
        self.makeModel = makeModel
    }

    @concurrent func load() async {
        guard model.withLock({ $0 == nil }) else { return }
        do {
            let loaded = try makeModel()
            model.withLock { $0 = loaded }
        } catch {
            logger.error("Movement model: \(String(describing: error), privacy: .public)")
        }
    }

    func movement(of exercise: Exercise.ID) -> MovementName? { model.withLock { $0 }?.movement(of: exercise) }

    func scores(for person: UserProfile, movements: Set<MovementName>, placesLeft: [MuscleGroup: Int]) -> [MovementName: Double]? {
        let places = Dictionary(placesLeft.map { ($0.key.nameInModel, $0.value) }, uniquingKeysWith: +)
        return model.withLock { $0 }?.scores(for: WorkoutInput(person: TrainedPerson(person), movements: movements, placesLeft: places))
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
