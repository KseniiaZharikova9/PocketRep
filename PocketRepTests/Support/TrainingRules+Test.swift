import Foundation
import OSLog
@testable import PocketRep

extension NextWorkoutBuilder {
    static func test() throws -> NextWorkoutBuilder {
        NextWorkoutBuilder(rules: try .test(), predictor: PersonalAbilityAdapter())
    }
}

extension ExerciseCatalog {
    static func test() throws -> ExerciseCatalog { try JSONFileLoader<ExerciseCatalog>(name: ResourceNames.exerciseCatalog).load() }
}

extension TrainingRules {
    static func test(catalog: ExerciseCatalog? = nil, ordering: any ExerciseOrdering = CatalogExerciseOrdering()) throws -> TrainingRules {
        let numbers = try TrainingRuleValues(try JSONFileLoader<TrainingRuleBook>(name: ResourceNames.trainingRules).load())
        return TrainingRules(
            catalog: try catalog ?? .test(),
            starting: StartingWeightAdvisor(rules: try JSONFileLoader(name: ResourceNames.startingWeightRules).load(), table: try .test()),
            numbers: numbers, scheme: try .test(), walks: try JSONFileLoader(name: ResourceNames.walkRules).load(),
            progress: try JSONFileLoader(name: ResourceNames.progressRules).load(), ordering: ordering)
    }
}

extension StartingWeightTable {
    static func test() throws -> StartingWeightTable { try JSONFileLoader<StartingWeightTable>(name: ResourceNames.startingWeights).load() }
}

extension SetScheme {
    static func test() throws -> SetScheme { try JSONFileLoader<SetScheme>(name: ResourceNames.setSchemes).load() }
}

extension ExerciseRankingAdapter {
    static func loaded() async -> ExerciseRankingAdapter {
        let ranking = ExerciseRankingAdapter(logger: .test)
        await ranking.load()
        return ranking
    }
}
