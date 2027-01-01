import SwiftUI

/// The whole block on one screen.
struct PlanView: View {
    @Bindable var coordinator: PlanCoordinator
    let store: TrainingStore
    let workoutCoordinator: WorkoutCoordinator
    let workoutBuilder: NextWorkoutBuilder
    let editor: any TrainingPlanEditing
    let onStartOver: () async -> Void
    var onBringBack: () async -> Void = {}
    @State private var confirmsReset = false
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            CardScreen {
                Text(store.plan.profile.goal.title).font(Typography.cardTitle).captionColor()
                CardSection(title: .planHowItWorks) {
                    ValuePair {
                        ValueWithCaption(
                            value: Units.number(PlanConstants.weeksInTrainingBlock, locale: locale), caption: .planFactWeeks,
                            font: Typography.mainValue)
                    } second: {
                        ValueWithCaption(
                            value: Units.number(store.plan.schedule.days.count, locale: locale), caption: .planFactDays,
                            font: Typography.mainValue)
                    }
                    Note(text: .planProgression)
                    Note(text: .personalAbout)
                    Note(text: store.predictions.status.text(needed: workoutBuilder.personal.checksNeeded))
                }
                if let week = store.progress.currentWeek {
                    WeekCard(
                        block: store.progress.block, week: week, workouts: store.progress.workouts(week: week), onOpen: coordinator.open
                    ) { workoutBuilder.preview($0, plan: store.plan, history: store.workouts, now: workoutCoordinator.now()) }
                }
                Button(.planAllWeeks) { coordinator.open(.allWeeks) }.secondaryActionStyle().elementID(.allWeeks)
                AdjustButton(isBlocked: store.draft != nil) { coordinator.present(.adjustment) }
                if store.canBringBackPreviousPlan { PreviousPlanCard(text: .earlierPlanSwitch, onBringBack: onBringBack) }
                PlanChangeList(store: store)
                Note(text: .programAdvice)
                WeeklySetsCard(volumes: weeklyVolume)
                Button(.sourcesTitle) { coordinator.open(.sources) }.secondaryActionStyle().elementID(.sources)
                Button(.privacyTitle) { coordinator.open(.privacy) }.secondaryActionStyle().elementID(.privacy)
            }
            .screenTitle(.tabPlan)
            .sheet(item: $coordinator.sheet, content: sheet)
            .planDestinations(
                store: store, workoutBuilder: workoutBuilder, workoutCoordinator: workoutCoordinator, onOpen: coordinator.open
            )
            .toolbar {
                Button(.programStartOver, systemImage: Icon.startOver) { confirmsReset = true }
                    .elementID(.startOver)
                    .confirmationDialog(Text(.programStartOverQuestion), isPresented: $confirmsReset, titleVisibility: .visible) {
                        Button(.programStartOverConfirm, role: .destructive) { Task { await onStartOver() } }.elementID(.confirmStartOver)
                    }
            }
        }
    }

    @ViewBuilder private func sheet(_ sheet: PlanCoordinator.Sheet) -> some View {
        switch sheet {
        case .adjustment:
            AdjustView(model: AdjustViewModel(store: store, workoutBuilder: workoutBuilder, editor: editor, now: workoutCoordinator.now)) {
                coordinator.present(.planSettings)
            }
            .logsScreen(.adjustment)
        case .planSettings:
            PlanSettingsView(model: PlanSettingsViewModel(store: store, catalog: workoutBuilder.catalog, now: workoutCoordinator.now))
                .logsScreen(.planSettings)
        }
    }

    private var weeklyVolume: [MuscleVolume] {
        MuscleGroup.allCases
            .map { MuscleVolume(muscle: $0, sets: store.plan.schedule.weeklySets(for: $0, in: workoutBuilder.catalog)) }
            .filter { $0.sets > 0 }
    }
}
