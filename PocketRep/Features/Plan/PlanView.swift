import SwiftUI

/// The whole block on one screen.
struct PlanView: View {
    @Bindable var coordinator: PlanCoordinator
    let store: TrainingStore
    let workoutCoordinator: WorkoutCoordinator
    let workoutBuilder: NextWorkoutBuilder
    let editor: any TrainingPlanEditing
    var onBringBack: () async -> Void = {}
    @Environment(\.locale) private var locale
    @Environment(ReminderService.self) private var reminders: ReminderService?

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            CardScreen {
                Text(store.plan.profile.goal.title).font(Typography.cardTitle).captionColor()
                ValuePair {
                    ValueWithCaption(
                        value: Units.number(PlanConstants.weeksInTrainingBlock, locale: locale), caption: .planFactWeeks,
                        font: Typography.mainValue)
                } second: {
                    ValueWithCaption(
                        value: Units.number(store.plan.schedule.days.count, locale: locale), caption: .planFactDays,
                        font: Typography.mainValue)
                }
                .card()
                if let week = store.progress.currentWeek {
                    WeekCard(
                        block: store.progress.block, week: week, workouts: store.progress.workouts(week: week), onOpen: coordinator.open
                    ) { workoutBuilder.preview($0, plan: store.plan, history: store.workouts, now: workoutCoordinator.now()) }
                }
                Button(.planAllWeeks) { coordinator.open(.allWeeks) }.secondaryActionStyle().elementID(.allWeeks)
                AdjustButton(isBlocked: store.draft != nil) { coordinator.present(.adjustment) }
                if store.canBringBackPreviousPlan { PreviousPlanCard(text: .earlierPlanSwitch, onBringBack: onBringBack) }
                PlanChangeList(store: store)
                WeeklySetsCard(volumes: weeklyVolume)
                HowItWorksCard(store: store, checksNeeded: workoutBuilder.personal.checksNeeded)
            }
            .screenTitle(.tabPlan)
            .sheet(item: $coordinator.sheet, content: sheet)
            .planDestinations(
                store: store, workoutBuilder: workoutBuilder, workoutCoordinator: workoutCoordinator, onOpen: coordinator.open
            )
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
            PlanSettingsView(
                model: PlanSettingsViewModel(
                    store: store, catalog: workoutBuilder.catalog, reminders: reminders, now: workoutCoordinator.now)
            )
            .logsScreen(.planSettings)
        }
    }

    private var weeklyVolume: [MuscleVolume] {
        MuscleGroup.allCases
            .map { MuscleVolume(muscle: $0, sets: store.plan.schedule.weeklySets(for: $0, in: workoutBuilder.catalog)) }
            .filter { $0.sets > 0 }
    }
}

/// For those who want to know. The plan itself comes first.
private struct HowItWorksCard: View {
    let store: TrainingStore
    let checksNeeded: Int

    var body: some View {
        ExpandableCard(title: .planHowItWorks, elementID: .howItWorks) {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                Note(text: .planProgression)
                Note(text: .programAdvice)
                Note(text: .personalAbout)
                Note(text: store.predictions.status.text(needed: checksNeeded))
            }
        }
    }
}
