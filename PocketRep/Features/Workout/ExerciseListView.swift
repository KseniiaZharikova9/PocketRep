import SwiftUI

/// All exercises of the workout, to see what is left or to change the order.
struct ExerciseListView: View {
    let model: WorkoutViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CardScreen {
                ForEach(Array(model.entries.enumerated()), id: \.element.id) { index, entry in
                    Button {
                        model.show(index)
                        dismiss()
                    } label: {
                        HStack(spacing: Spacing.medium) {
                            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                                Text(entry.exercise.name).font(Typography.rowTitle)
                                Text(.workoutSetsDone(done: entry.doneCount, total: entry.working.count))
                                    .font(Typography.rowDetail)
                                    .captionColor()
                            }
                            Spacer()
                            Image(systemName: entry.isDone ? Icon.done : index == model.index ? Icon.next : Icon.notDone)
                                .font(Typography.cardTitle)
                                .accessibilityHidden(true)
                        }
                        .card()
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == model.index ? .isSelected : [])
                }
            }
            .screenTitle(.workoutExercises)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }
                }
            }
        }
    }
}
