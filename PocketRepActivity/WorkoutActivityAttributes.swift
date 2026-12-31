import ActivityKit
import Foundation

/// The workout on the Lock Screen and in the Dynamic Island.
/// The app writes every text in its own language, so the widget only draws and needs no rules and no catalogs.
struct WorkoutActivityAttributes: ActivityAttributes {
    /// Which workout this is.
    let startedAt: Date

    struct ContentState: Codable, Hashable, Sendable {
        /// What to show now.
        let step: Step
        /// Nil when nothing counts down.
        let timer: Timer?
        /// Takes the place of `step` when the timer is over, because the app may be asleep then.
        let stepAfterTimer: Step?
        /// The start of the workout, moved by its pauses.
        let clockStart: Date
        /// Nil while the workout runs.
        let pausedAt: Date?
        /// Pause or resume. Nil after the end.
        let pauseButton: Button?
        /// The language of the app, for the timers that VoiceOver reads.
        let localeIdentifier: String
    }

    struct Step: Codable, Hashable, Sendable {
        enum Picture: Codable, Hashable, Sendable {
            case exercise(String)
            case walk, finished
        }

        /// A button pressed for another step does nothing, so a second tap never marks the next set.
        let id: String
        let picture: Picture
        let caption: String
        let title: String
        let detail: String?
        /// The shortest form, for the Dynamic Island.
        let short: String
        /// Buttons of equal weight that answer the question in `title`.
        var answers: [Button] = []
        var mainButton: Button?
        var otherButtons: [Button] = []
    }

    struct Button: Codable, Hashable, Sendable {
        let command: WorkoutCommand
        let title: String
    }

    struct Timer: Codable, Hashable, Sendable {
        let start: Date
        let end: Date
        var range: ClosedRange<Date> { start...max(start, end) }
    }
}

extension WorkoutActivityAttributes.ContentState {
    /// - Parameter isTimeUp: true once the system says that the content is out of date.
    func visibleStep(isTimeUp: Bool) -> WorkoutActivityAttributes.Step { isTimeUp ? stepAfterTimer ?? step : step }
}
