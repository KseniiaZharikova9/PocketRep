import SwiftUI

struct ExerciseHeader: View {
    let entry: WorkoutEntry
    let number: Int
    let total: Int
    let note: WorkoutViewModel.WeightNote?
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(entry.exercise.name).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            Text(.workoutProgress(exercise: number, total: total)).guideColor()
            // Needed to choose the weight. After the first set the room is for the rest timer.
            if entry.doneCount == 0 {
                if let last = entry.last {
                    Text(.workoutLastTime(result: SetText(entry.exercise, locale: locale).list(last.sets)))
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
                if entry.exercise.usesWeight || entry.last != nil {
                    Text(entry.weightSuggestion.text(for: entry.exercise, steps: entry.steps, locale: locale)).captionColor()
                }
            } else if let answer = entry.firstSetAnswer, !entry.isDone {
                Text(entry.staysAsPlanned ? .repsLeftResultKeep : answer.result(isHelp: entry.exercise.load == .assistance)).captionColor()
            }
            if entry.showsSpotterAdvice { Text(.workoutSpotter).fontWeight(.semibold) }
            if let note { Text(note.text).fontWeight(.semibold) }
        }
        .font(Typography.rowDetail)
    }
}
