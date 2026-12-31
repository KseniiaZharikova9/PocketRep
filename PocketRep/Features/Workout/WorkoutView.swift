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
                        if !dynamicTypeSize.isAccessibilitySize { controls }
                    }
                    .animation(reduceMotion ? nil : .snappy, value: model.currentSet?.id)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { toolbar }
            }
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
        if let walk = model.walk, walk.place == .before { WalkCard(state: walk, onStart: model.startWalk, onEnd: model.endWalk) }
        if let entry = model.current, model.walk?.place != .before {
            ExerciseHeader(entry: entry, number: model.index + 1, total: model.entries.count, note: model.weightNote)
            DemoCard(exercise: entry.exercise) {}
            if model.isOpener { Note(text: RuleID.abductionBeforeBridge.reason) }
            SetList(entry: entry, currentID: model.currentSet?.id) { set in
                set.isDone ? model.undoSet(set.id) : model.open(set.id)
            }
            if model.asksFirstSetAnswer {
                FirstSetCard(onAnswer: model.answer)
            } else if let set = model.currentSet {
                CurrentSetCard(model: model, entry: entry, set: set)
            }
            if model.asksRepsInReserve { RepsInReserveRow(answer: model.repsInReserveAnswer, onAnswer: model.answer) }
            // Where the last set was, so it is in sight at once.
            if let walk = model.walk { WalkCard(state: walk, onStart: model.startWalk, onEnd: model.endWalk) }
        }
        if dynamicTypeSize.isAccessibilitySize { controls }
        if let entry = model.current, model.walk?.place != .before {
            if let machine = model.machine { MachineMenu(model: model, machine: machine, exercise: entry.exercise) }
            TechniqueView(exercise: entry.exercise, tips: model.seenTips)
            if let tip = model.tip { TipCard(tip: tip) { Task { await model.dismissTip() } } }
            if !entry.isDone, !model.swapOptions.isEmpty {
                Button(.swapOpen) { coordinator.present(.swapExercise) }.secondaryActionStyle().elementID(.openSwap)
            }
            if !entry.isDone, model.nextIndex != nil {
                Button(.workoutSkipExercise, action: model.goToNext).secondaryActionStyle()
            }
            if entry.isDone, model.nextIndex == nil, !model.extraOptions.isEmpty {
                Button(.extraOpen) { coordinator.present(.addExercise) }.secondaryActionStyle()
            }
        }
    }

    private var controls: some View {
        WorkoutControls(model: model) { Task { await model.finish() } }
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
            Text(timerInterval: model.startedAt...Date.distantFuture, countsDown: false)
                .font(Typography.sectionTitle.monospacedDigit())
                .accessibilityHint(Text(.workoutElapsed))
        }
        ToolbarItem(placement: .primaryAction) {
            Button(.workoutExercises, systemImage: Icon.exercises) { coordinator.present(.exercises) }
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button(.workoutFinishShort) {
                if model.openSetCount > 0 { question = .finishEarly } else { Task { await model.finish() } }
            }
            .disabled(!model.hasProgress || model.isSaving)
            .confirmationDialog(
                Text(.workoutFinishEarlyQuestion(sets: model.openSetCount)),
                isPresented: asks(.finishEarly), titleVisibility: .visible
            ) {
                Button(.workoutFinish) { Task { await model.finish() } }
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
