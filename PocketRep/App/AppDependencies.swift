import Foundation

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
    let workoutActivity: any WorkoutActivityPresenting
    let restSound: any RestSoundPlaying
    let reminders: ReminderService
    let language: LanguageService
    let logger: any AppLogger
    let diagnostics: DiagnosticsService

    static func live() -> AppDependencies {
        // First, so that a crash in everything below is reported too.
        let diagnostics = DiagnosticsService(
            connection: SentryConnection(), store: DiagnosticsConsentStore(), countries: AppStoreCountry())
        return make(
            language: LanguageService(store: SystemLanguageStore(), units: WeightUnitStore()), reminderStore: ReminderStore(),
            diagnostics: diagnostics,
            logger: CombinedLogger(loggers: [ConsoleLogger(), SentryReporter()]), openStore: SwiftDataTrainingRepository.open)
    }

    static func make(
        language: LanguageService, reminderStore: (any ReminderStoring)? = nil, diagnostics: DiagnosticsService, logger: any AppLogger,
        openStore: @escaping AppCoordinator.StoreFactory
    ) -> AppDependencies {
        let catalog = exerciseCatalog(logger)
        let book = ruleBook(logger)
        let weights = startingWeights(logger)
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
            workoutActivity: WorkoutActivityService(language: language, logger: logger),
            restSound: RestSoundService(),
            reminders: ReminderService(
                store: reminderStore ?? ForgettingReminderStore(), alerts: ReminderAlerts(logger: logger), language: language),
            language: language,
            logger: logger,
            diagnostics: diagnostics
        )
    }

    /// The model chooses the exercises of a new plan. Without it, or when its plan does not pass the check, the rules make the plan alone.
    private static func planGenerator(_ rules: TrainingRules, _ model: any MovementScoring, _ logger: any AppLogger) -> any PlanGenerating {
        let validator = PlanValidator(rules: rules)
        let chooser = ModelExerciseChooser(selector: rules.selector, scoring: model)
        return PlanGeneratorWithFallback(
            preferred: ValidatedPlanGenerator(
                base: ModelPlanGenerator(planBuilder: TrainingPlanBuilder(rules: rules, chooser: chooser), scoring: model),
                validator: validator),
            fallback: ValidatedPlanGenerator(base: RulesPlanGenerator(planBuilder: TrainingPlanBuilder(rules: rules)), validator: validator)
        ) { logger.report(.planOfModelNotUsed, cause: $0) }
    }

    /// An empty catalog makes every new plan fail with a message instead of a crash.
    private static func exerciseCatalog(_ logger: any AppLogger) -> ExerciseCatalog {
        do {
            return try JSONFileLoader<ExerciseCatalog>(name: ResourceNames.exerciseCatalog).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.exerciseCatalog), cause: error)
            return ExerciseCatalog([])
        }
    }

    private static func ruleBook(_ logger: any AppLogger) -> TrainingRuleBook? {
        do {
            return try JSONFileLoader<TrainingRuleBook>(name: ResourceNames.trainingRules).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.trainingRules), cause: error)
            return nil
        }
    }

    private static func ruleNumbers(_ book: TrainingRuleBook?, _ logger: any AppLogger) -> TrainingRuleValues {
        guard let book else { return .careful }
        do {
            return try TrainingRuleValues(book)
        } catch {
            logger.report(.fileIncomplete(ResourceNames.trainingRules), cause: error)
            return .careful
        }
    }

    private static func startingWeightRules(_ logger: any AppLogger) -> StartingWeightRules {
        do {
            return try JSONFileLoader<StartingWeightRules>(name: ResourceNames.startingWeightRules).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.startingWeightRules), cause: error)
            return .careful
        }
    }

    private static func startingWeights(_ logger: any AppLogger) -> StartingWeightTable? {
        do {
            return try JSONFileLoader<StartingWeightTable>(name: ResourceNames.startingWeights).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.startingWeights), cause: error)
            return nil
        }
    }

    private static func setScheme(_ logger: any AppLogger) -> SetScheme {
        do {
            return try JSONFileLoader<SetScheme>(name: ResourceNames.setSchemes).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.setSchemes), cause: error)
            return .careful
        }
    }

    private static func walkRules(_ logger: any AppLogger) -> WalkRules? {
        do {
            return try JSONFileLoader<WalkRules>(name: ResourceNames.walkRules).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.walkRules), cause: error)
            return nil
        }
    }

    private static func progressRules(_ logger: any AppLogger) -> ProgressRules? {
        do {
            return try JSONFileLoader<ProgressRules>(name: ResourceNames.progressRules).load()
        } catch {
            logger.report(.fileUnreadable(ResourceNames.progressRules), cause: error)
            return nil
        }
    }

    func makeAppCoordinator() -> AppCoordinator {
        let editor = editor
        return AppCoordinator(openStore: openStore, canRun: { editor.canRun($0, history: $1) }, logger: logger)
    }

    func makeSessionKeeper() -> TrainingSessionKeeper {
        TrainingSessionKeeper { plan, repository in
            let store = makeStore(plan, repository: repository)
            return TrainingSession(
                store: store,
                workoutCoordinator: WorkoutCoordinator(
                    store: store, workoutBuilder: workoutBuilder, alerts: restAlerts, sound: restSound, activity: workoutActivity))
        }
    }

    func makeOnboarding(onComplete: @escaping (TrainingPlan) async -> Void) -> OnboardingViewModel {
        OnboardingViewModel(
            generator: generator, logger: logger, weightUnit: { language.weightUnit }, trainingDays: reminders.settings.days,
            saveTrainingDays: reminders.choose, onComplete: onComplete)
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
