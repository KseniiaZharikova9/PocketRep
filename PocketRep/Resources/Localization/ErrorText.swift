import Foundation

/// The only place where errors become sentences.

extension AppError {
    var message: LocalizedStringResource {
        switch self {
        case .savedPlanUnreadable: .errorSavedProgramUnreadable
        case .planNotSaved: .errorProgramNotSaved
        case .planNotSetAside: .errorProgramNotSetAside
        case .planNotBroughtBack: .errorProgramNotBroughtBack
        }
    }
}

extension PlanError {
    func message(in locale: Locale) -> LocalizedStringResource {
        switch self {
        case .profileOutOfRange: .errorProfileOutOfRange
        case .noSafeExercise(let muscle): .errorNoSafeExercise(muscle: muscle.title.string(in: locale))
        case .unsafePlan: .errorUnsafePlan
        case .generationFailed: .errorGenerationFailed
        }
    }
}

extension TrainingStoreError {
    var message: LocalizedStringResource {
        switch self {
        case .unreadable: .errorWorkoutsUnreadable
        case .notSaved: .errorWorkoutNotSaved
        case .notDeleted: .errorWorkoutNotDeleted
        }
    }
}
