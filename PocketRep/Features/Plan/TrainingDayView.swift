import SwiftUI

struct TrainingDayView: View {
    let model: TrainingDayViewModel
    /// Nil when the workout cannot be started from here.
    let action: WorkoutCoordinator.Action?
    let onStart: () -> Void
    @Environment(\.locale) private var locale

    private var leftOut: String { model.leftOutForTime.map { $0.name.string(in: locale) }.formatted(.list(type: .and).locale(locale)) }

    var body: some View {
        CardScreen {
            Text(model.day.focus.title).font(Typography.screenTitle).accessibilityAddTraits(.isHeader)
            Group {
                Note(text: model.isDeleted ? .dayDeleted : model.isLater ? .dayLaterAdvice : .dayLoadAdvice)
                ForEach(model.reasons, id: \.self) { Note(text: $0.text) }
                if model.isProtective { Note(text: .dayProtective) }
                if !model.leftOutForTime.isEmpty {
                    Note(text: .dayLeftOutForTime(minutes: PlanConstants.longestWorkoutWithWalksInMinutes, exercises: leftOut))
                }
                if model.leavesOutBar { Note(text: .dayBarTooHeavy(bar: LoadText.emptyBar(locale))) }
            }
            .padding(.bottom, Spacing.small)
            if let walk = model.day.walks?.before { WalkLine(place: .before, walk: walk).card().padding(.bottom, Spacing.large) }
            // Each card, and the clip in it, is made when it comes on screen.
            LazyVStack(alignment: .leading, spacing: Spacing.medium) {
                ForEach(model.rows) { ExerciseCard(row: $0) }
            }
            if let walk = model.day.walks?.after { WalkLine(place: .after, walk: walk).card() }
        }
        .bottomAction {
            if action == .blocked { Note(text: .dayBlocked).card() }
            if let action {
                Button(action == .resume ? .workoutResume : .workoutStart, action: onStart).elementID(.startWorkout)
                    .primaryActionStyle()
                    .disabled(action == .blocked)
            }
        }
        .environment(\.protectedAreas, model.protectedAreas)
        .screenTitle(.dayWeekTitle(week: model.week, day: model.day.id))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ExerciseCard: View {
    let row: TrainingDayViewModel.Row
    @Environment(\.locale) private var locale

    var body: some View {
        let exercise = row.exercise
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(exercise.name).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            DemoCard(exercise: exercise) {
                if let weightSuggestion = row.weightSuggestion, weightSuggestion.isFirstGuess, exercise.usesWeight {
                    Text(text.firstTitle).font(Typography.sectionTitle)
                }
                PlannedSetList(sets: row.sets, exercise: exercise)
                if let weightSuggestion = row.weightSuggestion, weightSuggestion.isFirstGuess, let weight = weightSuggestion.weightKg,
                    let note = text.note(exercise, weightKg: weight)
                {
                    Text(note).font(Typography.caption).captionColor()
                }
                ValueWithCaption(value: Units.seconds(row.planned.restSeconds, locale: locale), caption: .dayFactRest)
                if !exercise.isTimed {
                    Text(.dayRepsInReserve(reps: row.planned.repsInReserve)).font(Typography.rowDetail).captionColor()
                }
            }
        }
        .padding(.bottom, Spacing.large)
    }

    private var text: LoadText { LoadText(load: row.exercise.load, locale: locale) }
}
