import Foundation

/// What went wrong, for the log. Names only: values from the plan or the profile stay out of it.
enum AppProblem: Hashable, Sendable {
    /// A file of the app, by its name in `ResourceNames`.
    case fileUnreadable(String)
    case fileIncomplete(String)
    case storageNotOpened
    case savedPlanUnreadable, earlierPlanUnreadable
    case planNotCreated, planNotSaved, planNotSetAside, planNotBroughtBack, updatedPlanNotSaved
    case workoutsUnreadable, workoutNotSaved, workoutNotDeleted
    case eventNotSaved
    case notificationsNotAsked, restAlertNotScheduled, reminderNotScheduled, workoutNotOnLockScreen
    case movementModelUnavailable, planOfModelNotUsed

    /// Fixed, because the reports are grouped by it.
    var name: String {
        switch self {
        case .fileUnreadable: "file.unreadable"
        case .fileIncomplete: "file.incomplete"
        case .storageNotOpened: "storage.not_opened"
        case .savedPlanUnreadable: "plan.unreadable"
        case .earlierPlanUnreadable: "plan.earlier_unreadable"
        case .planNotCreated: "plan.not_created"
        case .planNotSaved: "plan.not_saved"
        case .planNotSetAside: "plan.not_set_aside"
        case .planNotBroughtBack: "plan.not_brought_back"
        case .updatedPlanNotSaved: "plan.update_not_saved"
        case .workoutsUnreadable: "workouts.unreadable"
        case .workoutNotSaved: "workout.not_saved"
        case .workoutNotDeleted: "workout.not_deleted"
        case .eventNotSaved: "event.not_saved"
        case .notificationsNotAsked: "notifications.not_asked"
        case .restAlertNotScheduled: "rest_alert.not_scheduled"
        case .reminderNotScheduled: "reminder.not_scheduled"
        case .workoutNotOnLockScreen: "workout.not_on_lock_screen"
        case .movementModelUnavailable: "movement_model.unavailable"
        case .planOfModelNotUsed: "plan.model_not_used"
        }
    }

    var details: [String: String] {
        switch self {
        case .fileUnreadable(let file), .fileIncomplete(let file): ["file": file]
        default: [:]
        }
    }
}

/// An error whose own name could hint at something about the user.
protocol NeutrallyReported: Error {
    /// Nil when the name of the case gives nothing away.
    var neutralName: String? { get }
}

extension PlanError: NeutrallyReported {
    /// Most often no exercise is left because an area of the body is protected.
    var neutralName: String? {
        guard case .noSafeExercise = self else { return nil }
        return "PlanError.incompleteWeek"
    }
}

/// The kind of an error without its description, which can contain saved values.
struct ErrorCode: Hashable, Sendable, CustomStringConvertible {
    let description: String

    init(_ error: any Error) {
        let own =
            (error as? any NeutrallyReported)?.neutralName ?? Self.caseName(error)
            ?? "\((error as NSError).domain) \((error as NSError).code)"
        let deeper = ((error as NSError).userInfo[NSUnderlyingErrorKey] as? any Error).map { ErrorCode($0).description }
        description = [own, deeper].compactMap { $0 }.joined(separator: " < ")
    }

    /// "PlanError.unsafePlan" for a case of an enum, without the values it holds.
    private static func caseName(_ error: any Error) -> String? {
        let mirror = Mirror(reflecting: error)
        guard mirror.displayStyle == .enum else { return nil }
        return "\(type(of: error)).\(mirror.children.first?.label ?? "\(error)")"
    }
}
