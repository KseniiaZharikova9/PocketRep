import MovementRanking
import OSLog
import Synchronization

/// Connects the ranking of the package with the types of the app. The file is read once, away from the main actor.
/// Until then, and if it cannot be read, there is no order and the rules decide alone.
final class ExerciseRankingAdapter: ExerciseRanking {
    private let ranker = Mutex<MovementRanker?>(nil)
    private let logger: Logger

    init(logger: Logger) { self.logger = logger }

    @concurrent func load() async {
        guard ranker.withLock({ $0 == nil }) else { return }
        do {
            let loaded = try MovementRanker()
            ranker.withLock { $0 = loaded }
        } catch {
            logger.error("Exercise ranking: \(String(describing: error), privacy: .public)")
        }
    }

    func replacements(
        for exercise: Exercise.ID, in workout: [Exercise.ID], allowed: [Exercise.ID], person: UserProfile, avoidSameMovement: Bool
    ) -> [Exercise.ID] {
        ranker.withLock { $0 }?.replacements(
            for: exercise, in: workout, allowed: allowed, person: RankingPerson(person), avoidSameMovement: avoidSameMovement) ?? []
    }
}

private extension RankingPerson {
    init(_ profile: UserProfile) {
        let sex: Sex =
            switch profile.sex {
            case .male: .male
            case .female: .female
            }
        self.init(sex: sex, age: profile.age, isTrained: profile.experience > .beginner)
    }
}
