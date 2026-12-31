import SwiftUI

/// The moving exercise, or a symbol where there is no clip.
struct StepPicture: View {
    let content: WorkoutActivityStatus

    var body: some View {
        Group {
            if case .exercise(let id) = content.step.picture, let motion = ExerciseMotion(exerciseID: id) {
                ExerciseMotionView(motion: motion, isMoving: !content.isPaused)
            } else {
                Image(systemName: content.icon).font(Typography.hero)
            }
        }
        .frame(width: ActivityLayout.pictureWidth, height: ActivityLayout.pictureHeight)
        .accessibilityHidden(true)
    }
}
