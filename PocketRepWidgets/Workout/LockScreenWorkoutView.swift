import SwiftUI

struct LockScreenWorkoutView: View {
    let content: WorkoutActivityStatus

    var body: some View {
        WorkoutStepView(content: content, place: ActivityLayout.lockScreen)
            .padding(Spacing.medium)
    }
}

/// What to do now, with its buttons.
struct WorkoutStepView: View {
    let content: WorkoutActivityStatus
    let place: ActivityLayout.Place

    var body: some View {
        VStack(spacing: Spacing.small) {
            HStack(spacing: Spacing.medium) {
                StepPicture(content: content, size: place.picture)
                StepText(content: content, titleLines: place.titleLines)
            }
            StepButtons(content: content, height: place.buttonHeight)
        }
        .foregroundStyle(.white)
        .environment(\.locale, content.locale)
    }
}
