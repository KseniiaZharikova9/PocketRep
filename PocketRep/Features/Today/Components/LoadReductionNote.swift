import SwiftUI

/// Why the next workout is easier, with a way back.
struct LoadReductionNote: View {
    let loadReduction: LoadReduction
    let reasons: [LoadReduction.Reason]
    let store: TrainingStore
    let workoutBuilder: NextWorkoutBuilder
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            ForEach(reasons, id: \.self) { Note(text: $0.text) }
            if loadReduction.parts.contains(where: { $0.reason == .lighterWeek }) {
                Button(.lighterWeekSkip) { Task { await store.setSkipsLighterWeek(true) } }.secondaryActionStyle()
            } else if loadReduction.isReturn,
                let trainingBreak = workoutBuilder.breaks.undoable(plan: store.plan, history: store.workouts, now: now)
            {
                Button(.breakForgotToLog) { Task { await store.answer(trainingBreak, trained: true) } }.secondaryActionStyle()
            }
        }
    }
}
