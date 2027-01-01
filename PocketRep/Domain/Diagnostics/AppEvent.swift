/// What the user did, for the log. Every case may leave the device with the user's consent.
/// Never add body data, protected areas, answers about pain, exercises, weights or repetitions here.
enum AppEvent: Hashable, Sendable {
    case screenShown(AppScreen)
    case onboardingStepFinished(Int)
    case planCreated, planSetAside, planBroughtBack
    case planChanged, planChangeUndone
    case adjustmentAnswered(TrainingEvent.Outcome)
    case exerciseSwapped
    case workoutStarted, workoutFinished, workoutLoggedLater, workoutCorrected, workoutDiscarded, workoutDeleted
    case blockStarted, breakAnswered, lighterWeekAnswered

    /// Fixed, because the reports are grouped by it.
    var name: String {
        switch self {
        case .screenShown: "screen.shown"
        case .onboardingStepFinished: "onboarding.step_finished"
        case .planCreated: "plan.created"
        case .planSetAside: "plan.set_aside"
        case .planBroughtBack: "plan.brought_back"
        case .planChanged: "plan.changed"
        case .planChangeUndone: "plan.change_undone"
        case .adjustmentAnswered: "adjustment.answered"
        case .exerciseSwapped: "exercise.swapped"
        case .workoutStarted: "workout.started"
        case .workoutFinished: "workout.finished"
        case .workoutLoggedLater: "workout.logged_later"
        case .workoutCorrected: "workout.corrected"
        case .workoutDiscarded: "workout.discarded"
        case .workoutDeleted: "workout.deleted"
        case .blockStarted: "block.started"
        case .breakAnswered: "break.answered"
        case .lighterWeekAnswered: "lighter_week.answered"
        }
    }

    var details: [String: String] {
        switch self {
        case .screenShown(let screen): ["screen": screen.rawValue]
        case .onboardingStepFinished(let number): ["step": "\(number)"]
        case .adjustmentAnswered(let outcome): ["outcome": outcome.rawValue]
        default: [:]
        }
    }
}

enum AppScreen: String, Sendable {
    case onboarding, today, plan, history, workout, adjustment, privacy, sources, licences, settings
    case planSettings = "plan_settings"
    case allWeeks = "all_weeks"
    case trainingDay = "training_day"
}

/// Work worth timing, because the user waits for it.
enum AppWork: String, Sendable {
    case openingStorage = "storage.opening"
    case creatingPlan = "plan.creating"
}

extension TrainingEvent.Kind {
    /// The same decision without what it was about.
    var appEvent: AppEvent {
        switch self {
        case .swapped: .exerciseSwapped
        case .planChanged: .planChanged
        case .adjusted(_, let outcome): .adjustmentAnswered(outcome)
        case .changeUndone: .planChangeUndone
        case .blockStarted: .blockStarted
        case .breakAnswered: .breakAnswered
        case .lighterWeekSkipped: .lighterWeekAnswered
        case .workoutDiscarded: .workoutDiscarded
        case .workoutDeleted: .workoutDeleted
        }
    }
}
