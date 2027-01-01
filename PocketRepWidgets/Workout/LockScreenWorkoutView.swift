import SwiftUI

/// What to do now, with its buttons.
struct LockScreenWorkoutView: View {
    let content: WorkoutActivityStatus

    var body: some View {
        VStack(spacing: Spacing.small) {
            HStack(spacing: Spacing.medium) {
                StepPicture(content: content, size: ActivityLayout.picture)
                StepText(content: content, titleLines: ActivityLayout.titleLines)
            }
            StepButtons(content: content, height: ActivityLayout.buttonHeight)
        }
        .foregroundStyle(.white)
        .environment(\.locale, content.locale)
        .padding(Spacing.medium)
    }
}
