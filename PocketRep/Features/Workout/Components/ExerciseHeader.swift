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
            // Needed to choose the weight. What was done last time is next to each set.
            if entry.doneCount == 0 {
                if entry.exercise.usesWeight || entry.last != nil {
                    Text(entry.weightSuggestion.text(for: entry.exercise, steps: entry.steps, locale: locale)).captionColor()
                }
            } else if let answer = entry.firstSetAnswer, !entry.isDone {
                Text(entry.staysAsPlanned ? .repsLeftResultKeep : answer.result(isHelp: entry.exercise.load == .assistance)).captionColor()
            }
            if entry.showsSpotterAdvice { Text(.workoutSpotter).fontWeight(.semibold) }
            if let note { Text(note.text(locale)).fontWeight(.semibold) }
        }
        .font(Typography.rowDetail)
    }
}
