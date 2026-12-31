import SwiftUI

/// What to do now, with the time of the rest or the walk as the biggest thing.
struct StepText: View {
    let content: WorkoutActivityStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(content.step.caption).lineLimit(1)
                Spacer(minLength: Spacing.xSmall)
                if content.state.pauseButton != nil { workoutTime }
            }
            .font(Typography.caption)
            .foregroundStyle(Palette.caption)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.small) {
                Text(content.step.title).font(Typography.sectionTitle).lineLimit(ActivityLayout.titleLines)
                    .minimumScaleFactor(ActivityLayout.smallestTextScale)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let timer = content.timer { ActivityTimer(timer: timer, pausedAt: content.state.pausedAt).font(Typography.value) }
            }
            if let detail = content.step.detail {
                Text(detail).font(Typography.rowDetail).lineLimit(1).minimumScaleFactor(ActivityLayout.smallestTextScale)
            }
        }
    }

    private var workoutTime: some View {
        Text(timerInterval: content.state.clockStart...Date.distantFuture, pauseTime: content.state.pausedAt, countsDown: false)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(width: ActivityLayout.workoutTimeWidth, alignment: .trailing)
    }
}

/// A timer takes all the width it can get, so it needs a fixed one.
struct ActivityTimer: View {
    let timer: WorkoutActivityAttributes.Timer
    let pausedAt: Date?

    var body: some View {
        Text(timerInterval: timer.range, pauseTime: pausedAt, countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .frame(width: ActivityLayout.timerWidth, alignment: .trailing)
    }
}

/// Beside the camera: the time that is left, or the sets that are done.
struct CompactStatus: View {
    let content: WorkoutActivityStatus

    var body: some View {
        if let timer = content.timer {
            Text(timerInterval: timer.range, pauseTime: content.state.pausedAt, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(width: ActivityLayout.compactTimerWidth, alignment: .trailing)
        } else {
            Text(content.step.short).monospacedDigit()
        }
    }
}
