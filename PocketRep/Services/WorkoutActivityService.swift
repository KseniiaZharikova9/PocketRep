import ActivityKit
import Foundation

@MainActor
final class WorkoutActivityService: WorkoutActivityPresenting {
    private typealias WorkoutActivity = Activity<WorkoutActivityAttributes>

    private let language: LanguageService
    private let logger: any AppLogger
    /// Updates one after the other, so an older one never comes last.
    private var updates: Task<Void, Never>?

    init(language: LanguageService, logger: any AppLogger) {
        self.language = language
        self.logger = logger
    }

    var locale: Locale { language.locale }

    func begin(_ workout: WorkoutViewModel) {
        let state = content(workout).state
        guard !shown.contains(where: { $0.attributes.startedAt == workout.startedAt }) else { return update(workout) }
        end()
        // The user can turn this off in Settings. The workout goes on without it.
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            let attributes = WorkoutActivityAttributes(startedAt: workout.startedAt)
            _ = try WorkoutActivity.request(attributes: attributes, content: Self.content(state))
        } catch {
            logger.report(.workoutNotOnLockScreen, cause: error)
        }
    }

    func update(_ workout: WorkoutViewModel) {
        let ids = shown.filter { $0.attributes.startedAt == workout.startedAt }.map(\.id)
        change(ids, to: .update(content(workout).state))
    }

    func finish(_ workout: WorkoutViewModel) {
        let removal = Date.now.addingTimeInterval(WorkoutConstants.secondsTheFinishedWorkoutStaysOnTheLockScreen)
        change(shown.map(\.id), to: .finish(content(workout).finished, removal: removal))
    }

    func end() { change(shown.map(\.id), to: .remove) }

    func finishUpdating() async { await updates?.value }

    private enum Change: Sendable {
        case update(WorkoutActivityAttributes.ContentState)
        case finish(WorkoutActivityAttributes.ContentState, removal: Date)
        case remove
    }

    private var shown: [WorkoutActivity] { WorkoutActivity.activities.filter { $0.activityState == .active || $0.activityState == .stale } }

    private func change(_ ids: [WorkoutActivity.ID], to change: Change) {
        guard !ids.isEmpty else { return }
        let previous = updates
        updates = Task {
            await previous?.value
            await Self.apply(change, to: ids)
        }
    }

    /// Activities cannot be handed from one actor to another, so this finds them again.
    @concurrent private static func apply(_ change: Change, to ids: [WorkoutActivity.ID]) async {
        for activity in WorkoutActivity.activities where ids.contains(activity.id) {
            switch change {
            case .update(let state): await activity.update(content(state))
            case .finish(let state, let removal): await activity.end(content(state), dismissalPolicy: .after(removal))
            case .remove: await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func content(_ workout: WorkoutViewModel) -> WorkoutActivityContent { WorkoutActivityContent(workout: workout, locale: locale) }

    /// The system draws the next step when the timer is over, even while the app is asleep.
    private nonisolated static func content(
        _ state: WorkoutActivityAttributes.ContentState
    ) -> ActivityContent<WorkoutActivityAttributes.ContentState> {
        ActivityContent(state: state, staleDate: state.pausedAt == nil ? state.timer?.end : nil)
    }
}
