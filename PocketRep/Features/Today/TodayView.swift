import SwiftUI

/// Answers one question: what do I do now?
struct TodayView: View {
    @Bindable var coordinator: TodayCoordinator
    let store: TrainingStore
    let workoutCoordinator: WorkoutCoordinator
    let workoutBuilder: NextWorkoutBuilder
    let language: LanguageService
    let editor: any TrainingPlanEditing
    let advisor: any NewBlockAdvising
    var onStartOver: () async -> Void = {}
    @Environment(ReminderService.self) private var reminders: ReminderService?
    /// Coming back on another day has to update the dates.
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            CardScreen {
                if store.isLoaded { content }
            }
            .screenTitle(.tabToday)
            .toolbar {
                Button(.settingsTitle, systemImage: Icon.settings) { coordinator.present(.settings) }.elementID(.settings)
            }
            .sheet(item: $coordinator.sheet, content: sheet)
            .planDestinations(
                store: store, workoutBuilder: workoutBuilder, workoutCoordinator: workoutCoordinator, onOpen: coordinator.open)
        }
    }

    @ViewBuilder private func sheet(_ sheet: TodayCoordinator.Sheet) -> some View {
        switch sheet {
        case .adjustment:
            AdjustView(model: AdjustViewModel(store: store, workoutBuilder: workoutBuilder, editor: editor, now: workoutCoordinator.now)) {
                coordinator.present(.planSettings)
            }
        case .planSettings:
            PlanSettingsView(
                model: PlanSettingsViewModel(
                    store: store, catalog: workoutBuilder.catalog, reminders: reminders, now: workoutCoordinator.now))
        case .settings:
            SettingsView(
                store: store, catalog: workoutBuilder.catalog, language: language, now: workoutCoordinator.now, onStartOver: onStartOver)
        case .newBlock(let offer):
            NewBlockView(
                model: NewBlockViewModel(offer: offer, store: store, catalog: workoutBuilder.catalog))
        case .logForgottenWorkout: LogForgottenWorkoutView(store: store, workoutCoordinator: workoutCoordinator)
        case .emptyBarQuestions: EmptyBarQuestionsView(checks: store.emptyBarQuestions, onSave: store.answerEmptyBarQuestions)
        }
    }

    @ViewBuilder private var content: some View {
        let progress = store.progress
        let _ = scenePhase
        let now = workoutCoordinator.now()
        let loadReduction = workoutBuilder.loadReduction(plan: store.plan, history: store.workouts, now: now)
        let question = store.draft == nil ? workoutBuilder.breaks.question(plan: store.plan, history: store.workouts, now: now) : nil
        if let week = progress.currentWeek {
            Text(.todayWeek(week: week, total: PlanConstants.weeksInTrainingBlock)).font(Typography.cardTitle).captionColor()
        }
        if store.plan.notice == .gymPlan { GymPlanCard { Task { await store.dismissNotice() } } }
        if let question {
            BreakCard(question: question) { trained in
                Task {
                    await store.answer(question, trained: trained)
                    if trained { coordinator.present(.logForgottenWorkout) }
                }
            }
        }
        BarbellView().frame(height: Artwork.todayHeight).padding(.horizontal, -Spacing.large)
        if let day = resumableDay {
            NextWorkoutCard(
                caption: .todayInProgress(day: day.id), day: day, action: .workoutResume, onStart: workoutCoordinator.resume)
        } else if let week = progress.currentWeek, let day = progress.nextDay {
            if progress.startsNewWeek { Text(.todayWeekDone(finished: week - 1, week: week)).font(Typography.rowTitle) }
            NextWorkoutCard(
                caption: .programNextSession(day: day.id), day: workoutBuilder.workout(day, plan: store.plan, loadReduction: loadReduction),
                trainingDay: trainingDay(now),
                onShowExercises: { coordinator.open(.workout(WorkoutPosition(block: progress.block, week: week, day: day.id))) },
                action: .workoutStart
            ) { workoutCoordinator.open(day) }
            AdjustButton(isBlocked: store.draft != nil) { coordinator.present(.adjustment) }
            LastChangeNote(store: store, now: now)
            if let loadReduction, question == nil {
                LoadReductionNote(
                    loadReduction: loadReduction, reasons: workoutBuilder.reasons(for: day, plan: store.plan, loadReduction: loadReduction),
                    store: store, workoutBuilder: workoutBuilder, now: now)
            }
            if loadReduction?.isReturn != true, workoutBuilder.recovery.advisesRest(before: day, history: store.workouts, now: now) {
                Note(text: .recoveryRestFirst)
            }
        } else {
            BlockDoneCard(
                block: progress.block,
                results: BlockResults(block: progress.block, workouts: store.workouts, catalog: workoutBuilder.catalog),
                catalog: workoutBuilder.catalog, onChange: { coordinator.present(.planSettings) }
            ) {
                // Usually there is nothing to ask, and the block simply starts.
                if let offer = advisor.offer(for: store.plan, history: store.workouts, now: now) {
                    coordinator.present(.newBlock(offer))
                } else {
                    await store.startNextBlock()
                }
            }
            if workoutBuilder.isBodyWeightOld(plan: store.plan, history: store.workouts, now: now) {
                BodyWeightCard(store: store, now: now)
            }
        }
        // One card with a button at a time.
        if question == nil, store.plan.notice == nil, !LastChangeNote.isShown(store, now: now), !store.emptyBarQuestions.isEmpty {
            EmptyBarCard(isEarned: store.emptyBarQuestions.contains(where: \.isEarned)) { coordinator.present(.emptyBarQuestions) }
        }
        if store.workouts.isEmpty { Note(text: .todayHowItWorks) }
        if let week = progress.currentWeek {
            WeekCard(block: progress.block, week: week, workouts: progress.workouts(week: week), onOpen: coordinator.open) {
                workoutBuilder.preview($0, plan: store.plan, history: store.workouts, now: now)
            }
        }
    }

    /// Nil when the user chose no days.
    private func trainingDay(_ now: Date) -> Weekday? {
        let calendar = Calendar.current
        let hasTrained = store.workouts.first.map { calendar.isDate($0.finishedAt, inSameDayAs: now) } ?? false
        return reminders?.settings.nextDay(from: now, hasTrainedToday: hasTrained, calendar: calendar)
    }

    private var resumableDay: TrainingDay? {
        store.draft.map { $0.day(in: store.plan.schedule) }
    }
}
