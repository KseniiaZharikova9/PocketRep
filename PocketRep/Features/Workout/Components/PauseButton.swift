import SwiftUI

/// The time of the workout. A tap stops all of its clocks, and another one lets them go on.
struct PauseButton: View {
    let start: Date
    let pausedAt: Date?
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.xSmall) {
                Image(systemName: pausedAt == nil ? Icon.pause : Icon.play).imageScale(.small)
                Text(timerInterval: start...Date.distantFuture, pauseTime: pausedAt, countsDown: false)
                    .font(Typography.sectionTitle.monospacedDigit())
            }
        }
        .accessibilityHint(Text(pausedAt == nil ? .workoutPause : .workoutContinue))
        .elementID(.pauseWorkout)
    }
}
