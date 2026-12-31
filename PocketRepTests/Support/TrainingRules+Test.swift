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
    static func test(catalog: ExerciseCatalog? = nil, starting: (any StartingWeightAdvising)? = nil) throws -> TrainingRules {
        let numbers = try TrainingRuleValues(try JSONFileLoader<TrainingRuleBook>(name: ResourceNames.trainingRules).load())
        return TrainingRules(
            catalog: try catalog ?? .test(),
            starting: try starting
                ?? StartingWeightAdvisor.test(),
            numbers: numbers, scheme: try .test(), walks: try JSONFileLoader(name: ResourceNames.walkRules).load(),
            progress: try JSONFileLoader(name: ResourceNames.progressRules).load())
    }
}

extension StartingWeightAdvisor {
    static func test() throws -> StartingWeightAdvisor {
        StartingWeightAdvisor(rules: try JSONFileLoader(name: ResourceNames.startingWeightRules).load(), table: try .test())
    }
}

extension StartingWeightTable {
    static func test() throws -> StartingWeightTable { try JSONFileLoader<StartingWeightTable>(name: ResourceNames.startingWeights).load() }
}

extension SetScheme {
    static func test() throws -> SetScheme { try JSONFileLoader<SetScheme>(name: ResourceNames.setSchemes).load() }
}

extension MovementModelAdapter {
    static func loaded() async -> MovementModelAdapter {
        let model = MovementModelAdapter(logger: .test)
        await model.load()
        return model
    }
}

extension ModelExerciseRanking {
    static func loaded() async throws -> ModelExerciseRanking {
        ModelExerciseRanking(catalog: try .test(), scoring: await MovementModelAdapter.loaded())
    }
}

extension TrainingPlanBuilder {
    /// As a new plan is made in the app.
    static func withModel(_ rules: TrainingRules) async -> TrainingPlanBuilder {
        TrainingPlanBuilder(
            rules: rules, chooser: ModelExerciseChooser(selector: rules.selector, scoring: await MovementModelAdapter.loaded()))
    }
}
