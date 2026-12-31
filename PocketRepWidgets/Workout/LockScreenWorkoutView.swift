import SwiftUI

struct LockScreenWorkoutView: View {
    let content: WorkoutActivityStatus

    var body: some View {
        VStack(spacing: Spacing.small) {
            HStack(spacing: Spacing.medium) {
                StepPicture(content: content)
                StepText(content: content)
            }
            StepButtons(content: content)
        }
        .padding(Spacing.medium)
        .foregroundStyle(.white)
        .environment(\.locale, content.locale)
    }
}
