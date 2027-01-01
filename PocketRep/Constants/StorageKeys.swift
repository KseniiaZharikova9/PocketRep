/// Keys of `UserDefaults`. A changed key would lose the saved answer.
enum StorageKeys {
    static let wasAskedAboutRestNotifications = "restAlertAsked"
    static let allowsDiagnostics = "allowsDiagnostics"
    /// The key iOS uses for the language of one app.
    static let appLanguages = "AppleLanguages"
}
