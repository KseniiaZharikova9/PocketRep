import SwiftUI

/// Everything that is not needed in most sets, in one place.
struct WorkoutMenu: View {
    let model: WorkoutViewModel
    let onPresent: (WorkoutCoordinator.Sheet) -> Void
    let onFinish: () -> Void

    var body: some View {
        Menu {
            if let entry = model.current, model.walk == nil {
                if !entry.isDone, !model.swapOptions.isEmpty {
                    Button(.swapOpen, systemImage: Icon.swap) { onPresent(.swapExercise) }.elementID(.openSwap)
                }
                if !entry.isDone, model.nextIndex != nil {
                    Button(.workoutSkipExercise, systemImage: Icon.forward, action: model.goToNext)
                }
                if let machine = model.machine { MachineMenu(model: model, machine: machine, exercise: entry.exercise) }
                Divider()
            }
            Button(.workoutExercises, systemImage: Icon.exercises) { onPresent(.exercises) }
            if !model.extraOptions.isEmpty { Button(.extraOpen, systemImage: Icon.more) { onPresent(.addExercise) } }
            if model.hasProgress {
                Button(.workoutFinish, systemImage: Icon.selected, action: onFinish).disabled(model.isSaving)
            }
        } label: {
            Label(.workoutMenu, systemImage: Icon.menu)
        }
        .elementID(.workoutMenu)
    }
}
