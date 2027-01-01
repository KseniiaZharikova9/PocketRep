import ActivityKit
import SwiftUI
import WidgetKit

/// The running workout on the Lock Screen and in the Dynamic Island.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenWorkoutView(content: WorkoutActivityStatus(context))
                .shownWhileLocked()
                .activityBackgroundTint(Palette.demoBackdrop)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let content = WorkoutActivityStatus(context)
            return DynamicIsland {
                // Beside the camera the texts would be cut off. Below it they have the whole width.
                DynamicIslandExpandedRegion(.bottom) {
                    WorkoutStepView(content: content, place: ActivityLayout.dynamicIsland).shownWhileLocked()
                }
            } compactLeading: {
                Image(systemName: content.icon).shownWhileLocked()
            } compactTrailing: {
                CompactStatus(content: content).shownWhileLocked()
            } minimal: {
                Image(systemName: content.icon).shownWhileLocked()
            }
        }
    }
}

extension View {
    /// Without this, iOS can draw grey blocks instead of the workout while the iPhone is locked.
    /// The card is there to be read without unlocking, and `PRIVACY.md` says so.
    fileprivate func shownWhileLocked() -> some View { unredacted() }
}

/// What to draw: the state from the app, and whether its timer is over.
struct WorkoutActivityStatus {
    let state: WorkoutActivityAttributes.ContentState
    let step: WorkoutActivityAttributes.Step
    /// Nil when nothing counts down any more.
    let timer: WorkoutActivityAttributes.Timer?

    init(_ context: ActivityViewContext<WorkoutActivityAttributes>) { self.init(context.state, isTimeUp: context.isStale) }

    init(_ state: WorkoutActivityAttributes.ContentState, isTimeUp: Bool) {
        self.state = state
        step = state.visibleStep(isTimeUp: isTimeUp)
        timer = isTimeUp ? nil : state.timer
    }

    var isPaused: Bool { state.pausedAt != nil }
    var locale: Locale { Locale(identifier: state.localeIdentifier) }
    var icon: String {
        if isPaused { return Icon.pause }
        return switch step.picture {
        case .exercise: Icon.today
        case .walk: Icon.walk
        case .finished: Icon.done
        }
    }
}
