import SwiftUI

struct WorkoutControls: View {
    let model: WorkoutViewModel
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: Spacing.medium) {
            if let end = model.restEndsAt {
                RestTimerView(end: end, pausedAt: model.pausedAt, onExtend: model.extendRest, onEnd: model.endRest)
            }
            if model.current?.isDone == true {
                if model.nextIndex == nil {
                    // The walk card asks first.
                    if model.walk == nil {
                        Button(.workoutFinish, action: onFinish).primaryActionStyle().disabled(model.isSaving).elementID(.finishWorkout)
                    }
                } else {
                    Button(.workoutNext, action: model.goToNext).primaryActionStyle().elementID(.nextExercise)
                }
            }
        }
        .animation(.snappy, value: model.restEndsAt)
    }
}
