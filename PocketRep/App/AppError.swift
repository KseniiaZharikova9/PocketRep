/// Problems with the saved plan that the user is told about in an alert.
enum AppError: Error, Equatable, CaseIterable {
    case savedPlanUnreadable
    case planNotSaved
    case planNotSetAside
    case planNotBroughtBack
}

extension AppError {
    /// The same problem in the log.
    var problem: AppProblem {
        switch self {
        case .savedPlanUnreadable: .savedPlanUnreadable
        case .planNotSaved: .planNotSaved
        case .planNotSetAside: .planNotSetAside
        case .planNotBroughtBack: .planNotBroughtBack
        }
    }
}
