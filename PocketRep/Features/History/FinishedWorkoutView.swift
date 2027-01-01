import SwiftUI

/// One finished workout. The numbers can be corrected, and the workout deleted.
struct FinishedWorkoutView: View {
    let store: TrainingStore
    let catalog: ExerciseCatalog
    let id: WorkoutLog.ID
    /// A copy while the user corrects the numbers.
    @State private var edited: WorkoutLog?
    @State private var confirmsDelete = false
    @State private var isBusy = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(store: TrainingStore, catalog: ExerciseCatalog, id: WorkoutLog.ID, isEditing: Bool = false) {
        self.store = store
        self.catalog = catalog
        self.id = id
        if isEditing { _edited = State(initialValue: store.workouts.first { $0.id == id }) }
    }

    var body: some View {
        CardScreen {
            if let workout = edited ?? store.workouts.first(where: { $0.id == id }) {
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    Text(workout.finishedAt, format: .dateTime.weekday(.wide).day().month(.wide).year().locale(locale)).font(
                        Typography.screenTitle)
                    Text(.historySession(block: workout.position.block, week: workout.position.week, day: workout.position.day)).font(
                        Typography.rowDetail
                    ).captionColor()
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                ForEach(workout.exercises.indices, id: \.self) { index in
                    if let exercise = catalog[workout.exercises[index].exerciseID] { card(workout.exercises[index], exercise, at: index) }
                }
                if edited == nil {
                    Button(.historyEdit, systemImage: Icon.edit) { edited = workout }.secondaryActionStyle().elementID(.editWorkout)
                } else {
                    // Rare and final, so it is not next to what is only read.
                    Button(.historyDelete, systemImage: Icon.delete, role: .destructive) { confirmsDelete = true }.secondaryActionStyle()
                        .confirmationDialog(Text(deleteQuestion), isPresented: $confirmsDelete, titleVisibility: .visible) {
                            Button(.historyDelete, role: .destructive) { delete() }
                        }
                }
            }
        }
        .bottomAction {
            if let edited {
                Button(.historySave) { save(edited) }.primaryActionStyle().disabled(isBusy)
            }
        }
        .disabled(isBusy)
        .toolbar {
            if edited != nil {
                ToolbarItem(placement: .cancellationAction) { Button(.historyCancel, systemImage: Icon.close) { edited = nil } }
            }
        }
        .screenTitle(title)
        .navigationBarBackButtonHidden(edited != nil)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var title: LocalizedStringResource? {
        store.workouts.first { $0.id == id }.map { .dayWeekTitle(week: $0.position.week, day: $0.position.day) }
    }

    private var deleteQuestion: LocalizedStringResource {
        store.opensAgainWhenDeleted(id) ? .historyDeleteQuestion : .historyDeleteOlderQuestion
    }

    private func card(_ log: ExerciseLog, _ exercise: Exercise, at index: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(exercise.name).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
            if log.machineNumber > 1 { Text(.machineNumber(number: log.machineNumber)).font(Typography.caption).captionColor() }
            if edited == nil, let workout = store.workouts.first(where: { $0.id == id }) {
                DoneSetList(sets: workout.doneSets(of: log), exercise: exercise)
            } else {
                ForEach(log.sets.indices, id: \.self) { number in
                    Text(.workoutSet(number: number + 1)).font(Typography.rowDetail).captionColor()
                    fields(log.sets[number], exercise, machine: log.machineNumber) { edited?.exercises[index].sets[number] = $0 }
                }
            }
        }
        .card()
    }

    @ViewBuilder private func fields(_ set: SetLog, _ exercise: Exercise, machine: Int, onChange: @escaping (SetLog) -> Void) -> some View {
        let isColumn = dynamicTypeSize.isAccessibilitySize
        if exercise.usesWeight {
            let text = LoadText(load: exercise.load, locale: locale)
            let steps = WeightSteps(
                exercise, step: store.plan.machine(for: exercise.id).step(of: machine), unit: locale.weightUnit)
            StepperField(
                title: text.title, value: text.value(set.weightKg), isColumn: isColumn, isEmpty: set.weightKg == nil,
                typing: .decimal { onChange(SetLog(count: set.count, weightKg: SetLimits.entered(text.weightKg(typed: $0), steps: steps))) }
            ) { up in
                guard let weight = SetLimits.weight(set.weightKg, up: up, steps: steps) else { return }
                onChange(SetLog(count: set.count, weightKg: weight))
            }
        }
        StepperField(
            title: exercise.isTimed ? .workoutTime : .workoutReps,
            value: exercise.isTimed ? Units.seconds(set.count, locale: locale) : Units.number(set.count, locale: locale),
            isColumn: isColumn,
            typing: .whole { onChange(SetLog(count: SetLimits.entered($0), weightKg: set.weightKg)) }
        ) { up in
            onChange(SetLog(count: SetLimits.count(set.count, up: up, isTimed: exercise.isTimed), weightKg: set.weightKg))
        }
    }

    private func save(_ workout: WorkoutLog) {
        isBusy = true
        Task {
            if await store.correct(workout) { edited = nil }
            isBusy = false
        }
    }

    private func delete() {
        isBusy = true
        Task {
            let isDeleted = await store.delete(id)
            isBusy = false
            if isDeleted { dismiss() }
        }
    }
}
