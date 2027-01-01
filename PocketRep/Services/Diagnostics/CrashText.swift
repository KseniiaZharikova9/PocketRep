/// The system's description of a crash can quote a value, such as a key that was there twice.
enum CrashText {
    private static let removed = "…"

    /// The same sentence without quotes and numbers.
    static func withoutValues(_ text: String) -> String {
        text.replacing(#/"[^"]*"|'[^']*'|\d+(\.\d+)?/#, with: removed)
    }
}
