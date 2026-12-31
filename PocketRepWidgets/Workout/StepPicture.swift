import SwiftUI

/// The moving exercise, or a symbol where there is no clip.
struct StepPicture: View {
    let content: WorkoutActivityStatus
    let size: CGSize

    var body: some View {
        Group {
            if case .exercise(let id) = content.step.picture, let motion = ExerciseMotion(exerciseID: id) {
                ExerciseMotionView(motion: motion, isMoving: !content.isPaused)
            } else {
                Image(systemName: content.icon).font(ActivityFont.symbol)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(.rect(cornerRadius: ActivityLayout.pictureCornerRadius))
        .accessibilityHidden(true)
    }
}
