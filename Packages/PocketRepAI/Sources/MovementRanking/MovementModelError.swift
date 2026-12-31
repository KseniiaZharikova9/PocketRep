/// Why the ranking could not be loaded.
public enum MovementModelError: Error, Equatable {
    case fileIsMissing
    case fileIsUnreadable
    /// The numbers in the file do not fit together.
    case sizesDoNotMatch
}
