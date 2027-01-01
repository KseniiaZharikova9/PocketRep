import SwiftUI
import Testing
@testable import PocketRep

/// Saves pictures of the screens. Runs only when a folder is given:
/// TEST_RUNNER_DESIGN_DIR=<folder> xcodebuild test ... -only-testing:PocketRepTests/ScreenPhotoTests
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["DESIGN_DIR"] != nil))
struct ScreenPhotoTests {
    private struct NoScene: Error {}

    /// Clips from a folder, to look at them before they are part of the app: TEST_RUNNER_DEMO_DIR=<folder>
    private struct FolderDemos: ExerciseDemoProviding {
        let folder: URL
        func demo(for id: Exercise.ID) -> ExerciseDemo? {
            let url = folder.appending(path: id + ".mp4")
            return FileManager.default.fileExists(atPath: url.path()) ? ExerciseDemo(video: url) : nil
        }
    }

    private var demos: any ExerciseDemoProviding {
        ProcessInfo.processInfo.environment["DEMO_DIR"].map { FolderDemos(folder: URL(filePath: $0)) } ?? BundledExerciseDemos()
    }

    private func save(_ view: some View, as name: String, text: DynamicTypeSize, _ language: LanguageService, scroll: Bool = false)
        async throws
    {
        let folder = try #require(ProcessInfo.processInfo.environment["DESIGN_DIR"])
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { throw NoScene() }
        let window = UIWindow(windowScene: scene)
        // iPhone 15 Pro, the phone this is used on.
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIHostingController(
            rootView: view.dynamicTypeSize(text).environment(\.exerciseDemos, demos).environment(\.locale, language.locale))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(1.2))
        if scroll, let content = scrollView(in: window) {
            let end = content.contentSize.height - content.bounds.height + content.adjustedContentInset.bottom
            content.setContentOffset(CGPoint(x: 0, y: max(end, -content.adjustedContentInset.top)), animated: false)
            try await Task.sleep(for: .seconds(0.5))
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try #require(image.pngData()).write(
            to: URL(filePath: folder).appending(path: (language.current == .english ? "" : language.current.rawValue + "-") + name + ".png")
        )
    }

    private func scrollView(in view: UIView) -> UIScrollView? {
        if let found = view as? UIScrollView, found.contentSize.height > found.bounds.height { return found }
        return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }

    private func onboarding(_ path: [OnboardingStep], _ language: LanguageService, error: PlanError? = nil) async -> OnboardingView {
        let model = OnboardingViewModel(generator: FakeGenerator(result: .failure(error ?? .generationFailed)), logger: .test) { _ in }
        if error != nil { await model.createPlan() }
        let coordinator = OnboardingCoordinator()
        coordinator.path = path
        return OnboardingView(language: language, model: model, coordinator: coordinator)
    }

    /// One language at a time with TEST_RUNNER_DESIGN_LANGUAGE=<en or ru>.
    private nonisolated static let languages =
        ProcessInfo.processInfo.environment["DESIGN_LANGUAGE"].flatMap(AppLanguage.init(identifier:)).map { [$0] } ?? AppLanguage.allCases

    @Test(arguments: [DynamicTypeSize.large, .accessibility5], languages)
    func screens(text: DynamicTypeSize, in chosen: AppLanguage) async throws {
        let language = LanguageService.test(chosen)
        let suffix = text.isAccessibilitySize ? "-largest-text" : ""
        let editor = TrainingPlanEditor(rules: try .test())
        let advisor = NewBlockAdvisor(rules: try .test(), editor: editor)
        let plan = try TrainingPlan.sample()
        let workoutBuilder = try NextWorkoutBuilder.test()
        let store = TrainingStore(plan: plan, repository: FakeRepository(), editor: TrainingPlanEditor(rules: try .test()), logger: .test)
        await store.load()
        let workoutCoordinator = WorkoutCoordinator(store: store, workoutBuilder: workoutBuilder, alerts: FakeRestAlerts())
        let steps = OnboardingStep.allCases

        try await save(await onboarding([], language), as: "1-welcome" + suffix, text: text, language)
        for step in steps {
            let path = Array(steps.prefix(step.number))
            try await save(await onboarding(path, language), as: "2-step\(step.number)" + suffix, text: text, language)
        }
        try await save(
            PlanReadyView(plan: plan, isSaving: false, onBack: {}) {}, as: "2-plan-ready" + suffix, text: text, language)
        try await save(
            SettingsView(store: store, catalog: workoutBuilder.catalog, language: language, now: { .now }) {}
                .environment(
                    ReminderService(store: ForgettingReminderStore(), alerts: ReminderAlerts(logger: .test), language: language)),
            as: "3-settings" + suffix, text: text, language)
        try await save(
            await onboarding(steps, language, error: .generationFailed), as: "2-step2-error" + suffix, text: text, language, scroll: true)
        try await save(
            TodayView(
                coordinator: TodayCoordinator(), store: store, workoutCoordinator: workoutCoordinator, workoutBuilder: workoutBuilder,
                language: language, editor: editor, advisor: advisor), as: "3-today" + suffix, text: text, language)
        try await save(
            PlanView(
                coordinator: PlanCoordinator(), store: store, workoutCoordinator: workoutCoordinator, workoutBuilder: workoutBuilder,
                editor: editor
            ) {}, as: "3-plan-end" + suffix, text: text, language, scroll: true)
        try await save(
            PlanView(
                coordinator: PlanCoordinator(), store: store, workoutCoordinator: workoutCoordinator, workoutBuilder: workoutBuilder,
                editor: editor
            ) {}, as: "3-plan" + suffix, text: text, language)
        let day = try #require(plan.schedule.days.first)
        try await save(
            NavigationStack {
                TrainingDayView(
                    model: TrainingDayViewModel(day: day, plan: plan, history: [], workoutBuilder: workoutBuilder, now: .now),
                    action: .start
                ) {}
            }, as: "4-day" + suffix, text: text, language)

        workoutCoordinator.open(day)
        let workout = try #require(workoutCoordinator.active)
        try await save(WorkoutView(model: workout, coordinator: workoutCoordinator), as: "7-workout-walk" + suffix, text: text, language)
        workout.endWalk(.done)
        try await save(WorkoutView(model: workout, coordinator: workoutCoordinator), as: "7-workout" + suffix, text: text, language)
        // The warm-up and the first working set.
        workout.completeSet()
        workout.completeSet()
        workout.asksAboutAlerts = false
        try await save(
            WorkoutView(model: workout, coordinator: workoutCoordinator), as: "7-workout-question" + suffix, text: text, language)
        workout.answer(.twoToThree)
        try await save(WorkoutView(model: workout, coordinator: workoutCoordinator), as: "7-workout-rest" + suffix, text: text, language)
        try await save(
            WorkoutView(model: workout, coordinator: workoutCoordinator), as: "7-workout-rest-end" + suffix, text: text, language,
            scroll: true)
        await workout.findSwapOptions()
        try await save(SwapExerciseView(model: workout), as: "7-workout-swap" + suffix, text: text, language)
        await workout.finish()
        try await save(WorkoutSummaryView(model: try #require(workout.summary)) {}, as: "8-summary" + suffix, text: text, language)
        try await save(
            TodayView(
                coordinator: TodayCoordinator(), store: store, workoutCoordinator: workoutCoordinator, workoutBuilder: workoutBuilder,
                language: language, editor: editor, advisor: advisor), as: "8-today-after" + suffix, text: text, language)
        workoutCoordinator.open(plan.schedule.days[1])
        let machines = try #require(workoutCoordinator.active)
        machines.endWalk(.skipped)
        for (name, isStack) in [("7-workout-machine", true), ("7-workout-plates", false)] {
            guard
                let index = machines.entries.firstIndex(where: {
                    $0.exercise.load.rules.isMachine && ($0.exercise.load == .plates) != isStack
                })
            else { continue }
            machines.show(index)
            if !isStack { for _ in 0..<4 { machines.changeWeight(up: true) } }
            try await save(WorkoutView(model: machines, coordinator: workoutCoordinator), as: name + suffix, text: text, language)
        }
        let experienced = TrainingStore(
            plan: try .sample(UserProfile(experience: .intermediate)), repository: FakeRepository(),
            editor: TrainingPlanEditor(rules: try .test()), logger: .test)
        await experienced.load()
        try await save(
            EmptyBarQuestionsView(checks: experienced.emptyBarQuestions) { _ in }, as: "3-bar-check" + suffix, text: text, language)
        try await save(
            TodayView(
                coordinator: TodayCoordinator(), store: experienced, workoutCoordinator: workoutCoordinator, workoutBuilder: workoutBuilder,
                language: language, editor: editor, advisor: advisor), as: "3-today-bar" + suffix, text: text, language, scroll: true)
        let diagnostics = DiagnosticsService(connection: FakeConnection(), store: FakeConsentStore(), countries: FakeStoreCountry())
        try await save(DiagnosticsQuestionView { _ in }, as: "1-diagnostics" + suffix, text: text, language)
        try await save(
            NavigationStack { PrivacyView() }.environment(diagnostics), as: "3-privacy" + suffix, text: text, language)
        try await save(NavigationStack { LicencesView() }, as: "3-licences" + suffix, text: text, language)
        try await save(StorageUnavailableView {}, as: "6-storage-error" + suffix, text: text, language)
    }

    /// Screens that appear only after some training.
    @Test(arguments: [DynamicTypeSize.large, .accessibility5], languages)
    func laterScreens(text: DynamicTypeSize, in chosen: AppLanguage) async throws {
        let language = LanguageService.test(chosen)
        let suffix = text.isAccessibilitySize ? "-largest-text" : ""
        let editor = TrainingPlanEditor(rules: try .test())
        let advisor = NewBlockAdvisor(rules: try .test(), editor: editor)
        let workoutBuilder = try NextWorkoutBuilder.test()
        let user = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(),
            plan: try .sample(UserProfile(experience: .intermediate, daysPerWeek: 4)))
        let first = try user.open()
        for _ in 0..<16 { first.changeWeight(up: true) }
        try await save(WorkoutView(model: first, coordinator: user.workoutCoordinator), as: "9-warm-up" + suffix, text: text, language)
        let shown = try #require(first.current).exercise
        try await save(
            CardScreen { TechniqueView(exercise: shown, tips: [.breathing], isExpanded: true) }, as: "9-technique" + suffix, text: text,
            language)
        try await save(AddExerciseView(model: first), as: "9-extras" + suffix, text: text, language)
        while first.currentSet != nil { first.completeSet() }
        await first.finish()
        func today() -> TodayView {
            TodayView(
                coordinator: TodayCoordinator(), store: user.store, workoutCoordinator: user.workoutCoordinator,
                workoutBuilder: workoutBuilder, language: language, editor: editor, advisor: advisor)
        }
        try await save(today(), as: "9-today-next-day" + suffix, text: text, language)
        user.wait(15 * 86_400)
        try await save(today(), as: "9-break" + suffix, text: text, language)
        try await save(
            LogForgottenWorkoutView(store: user.store, workoutCoordinator: user.workoutCoordinator), as: "9-forgotten" + suffix, text: text,
            language)
        await user.store.answer(
            try #require(workoutBuilder.breaks.question(plan: user.store.plan, history: user.store.workouts, now: user.date)),
            trained: false)
        try await save(today(), as: "9-return" + suffix, text: text, language)
        let settings = PlanSettingsViewModel(store: user.store, catalog: workoutBuilder.catalog, now: { .now })
        settings.profile.preferredSplit = .fullBody
        try await save(PlanSettingsView(model: settings), as: "10-settings" + suffix, text: text, language)
        try await save(PlanSettingsView(model: settings), as: "10-settings-end" + suffix, text: text, language, scroll: true)
        _ = await settings.apply()
        try await save(
            PlanView(
                coordinator: PlanCoordinator(), store: user.store, workoutCoordinator: user.workoutCoordinator,
                workoutBuilder: workoutBuilder, editor: editor
            ) {}.environment(\.exerciseCatalog, workoutBuilder.catalog), as: "10-plan-changed" + suffix, text: text, language)
        try await save(
            NavigationStack { SourcesView() }.environment(
                \.ruleBook, try JSONFileLoader<TrainingRuleBook>(name: ResourceNames.trainingRules).load()), as: "9-sources" + suffix,
            text: text, language)
    }

    /// A whole block, its results and the history.
    @Test(arguments: [DynamicTypeSize.large, .accessibility5], languages)
    func historyScreens(text: DynamicTypeSize, in chosen: AppLanguage) async throws {
        let language = LanguageService.test(chosen)
        let suffix = text.isAccessibilitySize ? "-largest-text" : ""
        let editor = TrainingPlanEditor(rules: try .test())
        let advisor = NewBlockAdvisor(rules: try .test(), editor: editor)
        let workoutBuilder = try NextWorkoutBuilder.test()
        let user = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(), plan: try .sample(UserProfile(experience: .intermediate)))
        try await save(
            HistoryView(coordinator: HistoryCoordinator(), store: user.store, catalog: workoutBuilder.catalog, now: { user.date }),
            as: "11-history-empty" + suffix, text: text, language)
        for _ in 0..<8 { _ = try await user.train() }
        try await save(
            NavigationStack { AllWeeksView(store: user.store, workoutBuilder: workoutBuilder) { _ in } }, as: "11-weeks" + suffix,
            text: text, language)
        for _ in 8..<18 { _ = try await user.train() }
        try await save(
            TodayView(
                coordinator: TodayCoordinator(), store: user.store, workoutCoordinator: user.workoutCoordinator,
                workoutBuilder: workoutBuilder, language: language, editor: editor, advisor: advisor), as: "11-block-done" + suffix,
            text: text, language)
        try await save(
            HistoryView(coordinator: HistoryCoordinator(), store: user.store, catalog: workoutBuilder.catalog, now: { user.date }),
            as: "11-history" + suffix, text: text, language)
        let histories = ExerciseHistory.all(in: user.store.workouts, catalog: workoutBuilder.catalog)
        let shown = try #require(
            histories.max { Set($0.results(machine: 1).map(\.best)).count < Set($1.results(machine: 1).map(\.best)).count })
        try await save(NavigationStack { ExerciseHistoryView(history: shown) }, as: "11-exercise" + suffix, text: text, language)
        let last = try #require(user.store.workouts.first).id
        try await save(
            NavigationStack { FinishedWorkoutView(store: user.store, catalog: workoutBuilder.catalog, id: last) },
            as: "11-session" + suffix, text: text, language)
        try await save(
            NavigationStack { FinishedWorkoutView(store: user.store, catalog: workoutBuilder.catalog, id: last, isEditing: true) },
            as: "11-session-edit" + suffix, text: text, language)
    }

    /// The sheet with ready answers and what they lead to.
    @Test(arguments: [DynamicTypeSize.large, .accessibility5], languages)
    func adjustScreens(text: DynamicTypeSize, in chosen: AppLanguage) async throws {
        let language = LanguageService.test(chosen)
        let suffix = text.isAccessibilitySize ? "-largest-text" : ""
        let workoutBuilder = try NextWorkoutBuilder.test(), editor = TrainingPlanEditor(rules: try .test())
        let advisor = NewBlockAdvisor(rules: try .test(), editor: editor)
        let user = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(), plan: try .sample(UserProfile(experience: .intermediate)))
        for _ in 0..<4 { _ = try await user.train() }
        func model() -> AdjustViewModel {
            AdjustViewModel(store: user.store, workoutBuilder: workoutBuilder, editor: editor, now: { user.date })
        }
        func sheet(_ path: [AdjustRoute] = []) -> AdjustView {
            let coordinator = AdjustCoordinator()
            coordinator.path = path
            return AdjustView(model: model(), coordinator: coordinator) {}
        }
        try await save(sheet(), as: "12-adjust" + suffix, text: text, language)
        for (name, route) in [
            ("hurts", AdjustRoute.topic(.hurts)), ("lighter", .result(.tooHard, hurts: false)),
            ("shorter", .result(.shorter(minutes: 20), hurts: false)), ("knee", .result(.hurts(.knee), hurts: true)),
            ("ill", .result(.stillIll, hurts: false)),
        ] {
            try await save(sheet([route]), as: "12-adjust-" + name + suffix, text: text, language)
        }
        guard case .propose(let proposal) = model().result(for: .tooHard) else { Issue.record("no change"); return }
        #expect(await model().apply(.tooHard, proposal))
        try await save(
            TodayView(
                coordinator: TodayCoordinator(), store: user.store, workoutCoordinator: user.workoutCoordinator,
                workoutBuilder: workoutBuilder, language: language, editor: editor, advisor: advisor
            ).environment(\.exerciseCatalog, workoutBuilder.catalog),
            as: "12-today" + suffix, text: text, language)
    }

    /// The question after the last set, and where the plan says how far the small model is.
    @Test(arguments: [DynamicTypeSize.large, .accessibility5], languages)
    func personalScreens(text: DynamicTypeSize, in chosen: AppLanguage) async throws {
        let language = LanguageService.test(chosen)
        let suffix = text.isAccessibilitySize ? "-largest-text" : ""
        let workoutBuilder = try NextWorkoutBuilder.test()
        let user = try await TrainingScenario(
            repository: try SwiftDataTrainingRepository.inMemory(), plan: try .sample(UserProfile(experience: .intermediate)))
        let workoutCoordinator = WorkoutCoordinator(store: user.store, workoutBuilder: workoutBuilder, alerts: FakeRestAlerts())
        workoutCoordinator.open(try #require(user.store.progress.nextDay))
        let workout = try #require(workoutCoordinator.active)
        workout.show(try #require(workout.entries.firstIndex { $0.exercise.load == .dumbbells }))
        while workout.currentSet != nil { workout.completeSet() }
        workout.answer(.two)
        try await Task.sleep(for: .milliseconds(200))
        workout.asksAboutAlerts = false
        try await save(WorkoutView(model: workout, coordinator: workoutCoordinator), as: "13-spare" + suffix, text: text, language)
        try await save(
            PlanView(
                coordinator: PlanCoordinator(), store: user.store, workoutCoordinator: workoutCoordinator, workoutBuilder: workoutBuilder,
                editor: TrainingPlanEditor(rules: try .test())
            ) {}, as: "13-plan" + suffix, text: text, language)
    }

    /// The start of a block with something to accept, the level alone, and the question about the body weight.
    @Test(arguments: [DynamicTypeSize.large, .accessibility5], languages)
    func newBlockScreens(text: DynamicTypeSize, in chosen: AppLanguage) async throws {
        let language = LanguageService.test(chosen)
        let suffix = text.isAccessibilitySize ? "-largest-text" : ""
        let workoutBuilder = try NextWorkoutBuilder.test()
        let user = try await TrainingScenario(repository: try SwiftDataTrainingRepository.inMemory())
        while user.store.progress.currentWeek != nil { try await user.train(spare: .two) }
        let offers: [(name: String, offer: NewBlockOffer)] = [
            (
                "changes",
                .changes([
                    .init(exercise: "leg-press", change: .lighterStart("leg-press", weightKg: 90), reason: .standstill(weeks: 8)),
                    .init(
                        exercise: "assisted-pull-up", change: .replace("assisted-pull-up", with: "pull-up"), reason: .noHelpNeeded,
                        isHarder: true),
                ])
            ), ("level", .level(.init(next: .intermediate, months: 3))),
        ]
        for (name, offer) in offers {
            let model = NewBlockViewModel(offer: offer, store: user.store, catalog: workoutBuilder.catalog)
            model.answer("leg-press", accepts: true)
            try await save(NewBlockView(model: model), as: "14-new-block-" + name + suffix, text: text, language)
        }
        try await save(
            CardScreen { BodyWeightCard(store: user.store, now: user.date) }, as: "14-body-weight" + suffix, text: text, language)
        let settings = PlanSettingsViewModel(store: user.store, catalog: workoutBuilder.catalog, now: { [user] in user.date })
        settings.age += 1
        try await save(PlanSettingsView(model: settings), as: "14-settings" + suffix, text: text, language, scroll: true)
    }
}
