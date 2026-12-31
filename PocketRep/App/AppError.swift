/// Problems with the saved plan that the user is told about in an alert.
enum AppError: Error, Equatable, CaseIterable {
    case savedPlanUnreadable
    case planNotSaved
    case planNotSetAside
    case planNotBroughtBack
}
