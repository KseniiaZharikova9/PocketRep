import SwiftUI

struct WorkoutView: View {
    @Bindable var model: WorkoutViewModel
    @Bindable var coordinator: WorkoutCoordinator
    @State private var question: Question?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Question { case leave, finishEarly }

    var body: some View {
        if let summary = model.summary {
            WorkoutSummaryView(model: summary) { dismiss() }.sensoryFeedback(.success, trigger: true)
        } else {
            NavigationStack {
                CardScreen { content }
                    .environment(\.protectedAreas, model.protectedAreas)
                    .bottomAction {
                        if !dynamicTypeSize.isAccessibilitySize { panel }
                    }
                    .animation(reduceMotion ? nil : .snappy, value: model.currentSet?.id)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { toolbar }
            }
            .task(id: model.swapQuestion) { await model.findSwapOptions() }
            .alert(Text(.restAlertQuestion), isPresented: $model.asksAboutAlerts) {
                Button(.restAlertAllow) { Task { await model.allowAlerts() } }
                Button(.restAlertDecline, role: .cancel) { model.declineAlerts() }
            } message: {
                Text(.restAlertReason)
            }
            .sheet(item: $coordinator.sheet) { sheet in
                switch sheet {
                case .exercises: ExerciseListView(model: model)
                case .swapExercise: SwapExerciseView(model: model)
                case .addExercise: AddExerciseView(model: model)
                }
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: model.restEndsAt) { $1 != nil }
        }
    }

    @ViewBuilder private var content: some View {
        if let walk = model.walk, walk.place == .before {
            WalkCard(state: walk, pausedAt: model.pausedAt, onStart: model.startWalk, onEnd: model.endWalk)
        }
        if let entry = model.current, model.walk?.place != .before {
            ExerciseHeader(entry: entry, number: model.index + 1, total: model.entries.count, note: model.weightNote)
            DemoCard(exercise: entry.exercise, showsCue: !entry.isBegun) {}
            if model.isOpener { Note(text: RuleID.abductionBeforeBridge.reason) }
            SetList(entry: entry, currentID: model.currentSet?.id, onOpen: model.open, onMark: model.toggleSet)
            // Where the last set was, so it is in sight at once.
            if let walk = model.walk { WalkCard(state: walk, pausedAt: model.pausedAt, onStart: model.startWalk, onEnd: model.endWalk) }
        }
        // A pinned panel with very large text would cover the whole page.
        if dynamicTypeSize.isAccessibilitySize { panel }
        if let entry = model.current, model.walk?.place != .before {
            TechniqueView(exercise: entry.exercise, tips: model.seenTips, showsCue: entry.isBegun)
            if let tip = model.tip { TipCard(tip: tip) }
        }
    }

    private var panel: some View {
        WorkoutPanel(model: model) { Task { await model.finish() } }
            .animation(reduceMotion ? nil : .snappy, value: model.panel)
            .animation(reduceMotion ? nil : .snappy, value: model.restEndsAt)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(.workoutClose, systemImage: Icon.close) {
                if model.isUntouched { discard() } else { question = .leave }
            }
            .elementID(.closeWorkout)
            .confirmationDialog(Text(.workoutLeaveQuestion), isPresented: asks(.leave), titleVisibility: .visible) {
                Button(.workoutLeaveKeep) { dismiss() }.elementID(.keepWorkout)
                Button(.workoutDiscardConfirm, role: .destructive, action: discard)
            }
        }
        ToolbarItem(placement: .principal) {
            PauseButton(start: model.clockStart, pausedAt: model.pausedAt) { model.pausedAt == nil ? model.pause() : model.resume() }
        }
        ToolbarItem(placement: .primaryAction) {
            WorkoutMenu(model: model, onPresent: coordinator.present) {
                if model.openSetCount > 0 { question = .finishEarly } else { Task { await model.finish() } }
            }
            .confirmationDialog(
                Text(.workoutFinishEarlyQuestion(sets: model.openSetCount)),
                isPresented: asks(.finishEarly), titleVisibility: .visible
            ) {
                Button(.workoutFinish) { Task { await model.finish() } }.elementID(.confirmFinishEarly)
            }
        }
    }

    private func discard() {
        Task { if await model.discard() { dismiss() } }
    }

    private func asks(_ expected: Question) -> Binding<Bool> {
        Binding {
            question == expected
        } set: {
            if !$0, question == expected { question = nil }
        }
    }
}
