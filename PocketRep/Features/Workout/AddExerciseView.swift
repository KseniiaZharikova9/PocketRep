import SwiftUI

/// Small muscles that can be added to one workout.
struct AddExerciseView: View {
    let model: WorkoutViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CardScreen {
                Note(text: .extraHelp)
                ForEach(MuscleGroup.allCases.filter(\.isSmall), id: \.self) { muscle in
                    let options = model.extraOptions.filter { $0.muscle == muscle }
                    if !options.isEmpty {
                        Text(muscle.title).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader).padding(.top, Spacing.small)
                        ForEach(options) { exercise in
                            Button {
                                model.addExtra(exercise)
                                dismiss()
                            } label: {
                                Text(exercise.name).font(Typography.rowTitle).card()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .screenTitle(.extraOpen)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }
                }
            }
        }
    }
}
