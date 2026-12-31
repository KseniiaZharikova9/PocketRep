import Foundation
import OSLog

/// The one place where concrete services are chosen. Everything else receives them.
@MainActor
struct AppDependencies {
    let catalog: ExerciseCatalog
    let generator: any PlanGenerating
    let openStore: AppCoordinator.StoreFactory
    let workoutBuilder: NextWorkoutBuilder
    let editor: any TrainingPlanEditing
    let advisor: any NewBlockAdvising
    /// Chooses the exercises of a new plan and orders the choices of a swap.
    let movementModel: any MovementScoring
    let ruleBook: TrainingRuleBook?
    let startingWeights: StartingWeightTable?
    let restAlerts: any RestNotifying
    let language: LanguageService
    let logger: Logger

    static func live() -> AppDependencies {
        make(language: LanguageService(store: SystemLanguageStore()), openStore: SwiftDataTrainingRepository.open)
    }

    static func make(language: LanguageService, openStore: @escaping AppCoordinator.StoreFactory) -> AppDependencies {
        let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "PocketRep", category: "app")
        let catalog = exerciseCatalog(logger)
        let book = ruleBook(logger)
        let weights = startingWeights(catalog, logger)
        let rules = TrainingRules(
            catalog: catalog, starting: StartingWeightAdvisor(rules: startingWeightRules(logger), table: weights),
            numbers: ruleNumbers(book, logger), scheme: setScheme(logger), walks: walkRules(logger), progress: progressRules(logger))
        let model = MovementModelAdapter(logger: logger)
        let editor = TrainingPlanEditor(rules: rules, ranking: ModelExerciseRanking(catalog: catalog, scoring: model))
        return AppDependencies(
            catalog: catalog,
            generator: planGenerator(rules, model, logger),
            openStore: openStore,
            workoutBuilder: NextWorkoutBuilder(rules: rules, predictor: PersonalAbilityAdapter()),
            editor: editor,
            advisor: NewBlockAdvisor(rules: rules, editor: editor),
            movementModel: model,
            ruleBook: book,
            startingWeights: weights,
            restAlerts: RestNotificationService(language: language, logger: logger),
            language: language,
            logger: logger
        )
    }

    /// The model chooses the exercises of a new plan. Without it, or when its plan does not pass the check, the rules make the plan alone.
    private static func planGenerator(_ rules: TrainingRules, _ model: any MovementScoring, _ logger: Logger) -> any PlanGenerating {
        let validator = PlanValidator(rules: rules)
        let chooser = ModelExerciseChooser(selector: rules.selector, scoring: model)
        return PlanGeneratorWithFallback(
            preferred: ValidatedPlanGenerator(
                base: ModelPlanGenerator(planBuilder: TrainingPlanBuilder(rules: rules, chooser: chooser), scoring: model),
                validator: validator),
            fallback: ValidatedPlanGenerator(base: RulesPlanGenerator(planBuilder: TrainingPlanBuilder(rules: rules)), validator: validator)
        ) { logger.error("Plan of the model: \(String(describing: $0), privacy: .public)") }
    }

    /// An empty catalog makes every new plan fail with a message instead of a crash.
    private static func exerciseCatalog(_ logger: Logger) -> ExerciseCatalog {
        do {
            return try JSONFileLoader<ExerciseCatalog>(name: ResourceNames.exerciseCatalog).load()
        } catch {
            logger.fault("Exercise catalog: \(String(describing: error), privacy: .public)")
            return ExerciseCatalog([])
        }
    }

    private static func ruleBook(_ logger: Logger) -> TrainingRuleBook? {
        do {
            return try JSONFileLoader<TrainingRuleBook>(name: ResourceNames.trainingRules).load()
        } catch {
            logger.error("Training rules: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private static func ruleNumbers(_ book: TrainingRuleBook?, _ logger: Logger) -> TrainingRuleValues {
        guard let book else { return .careful }
        do {
            return try TrainingRuleValues(book)
        } catch {
            logger.error("Training rule numbers: \(String(describing: error), privacy: .public)")
            return .careful
        }
    }

    private static func startingWeightRules(_ logger: Logger) -> StartingWeightRules {
        do {
            return try JSONFileLoader<StartingWeightRules>(name: ResourceNames.startingWeightRules).load()
        } catch {
            logger.error("Starting weight rules: \(String(describing: error), privacy: .public)")
            return .careful
        }
    }

    private static func startingWeights(_ catalog: ExerciseCatalog, _ logger: Logger) -> StartingWeightTable? {
        do {
            let table = try JSONFileLoader<StartingWeightTable>(name: ResourceNames.startingWeights).load()
            for issue in table.issues(in: catalog) { logger.info("Starting weights: \(String(describing: issue), privacy: .public)") }
            return table
        } catch {
            logger.error("Starting weights: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private static func setScheme(_ logger: Logger) -> SetScheme {
        do {
            return try JSONFileLoader<SetScheme>(name: ResourceNames.setSchemes).load()
        } catch {
            logger.error("Set scheme: \(String(describing: error), privacy: .public)")
            return .careful
        }
    }

    private static func walkRules(_ logger: Logger) -> WalkRules? {
        do {
            return try JSONFileLoader<WalkRules>(name: ResourceNames.walkRules).load()
        } catch {
            logger.error("Walk rules: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private static func progressRules(_ logger: Logger) -> ProgressRules? {
        do {
            return try JSONFileLoader<ProgressRules>(name: ResourceNames.progressRules).load()
        } catch {
            logger.error("Progress rules: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    func makeAppCoordinator() -> AppCoordinator {
        let editor = editor
        return AppCoordinator(openStore: openStore, canRun: { editor.canRun($0, history: $1) }, logger: logger)
    }

    func makeOnboarding(onComplete: @escaping (TrainingPlan) async -> Void) -> OnboardingViewModel {
        OnboardingViewModel(generator: generator, onComplete: onComplete)
    }

    func makeStore(_ plan: TrainingPlan, repository: any TrainingRepository) -> TrainingStore {
        let workoutBuilder = workoutBuilder
        return TrainingStore(
            plan: plan, repository: repository, editor: editor, logger: logger,
            predict: { await Self.predict(workoutBuilder, $0, $1, $2) })
    }

    @concurrent private static func predict(
        _ workoutBuilder: NextWorkoutBuilder, _ plan: TrainingPlan, _ history: [WorkoutLog], _ now: Date
    ) async -> PersonalPredictions {
        workoutBuilder.predictions(plan: plan, history: history, now: now)
    }
}
