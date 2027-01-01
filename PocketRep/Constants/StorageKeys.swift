/// Keys of `UserDefaults`. A changed key would lose the saved answer.
enum StorageKeys {
    static let wasAskedAboutRestNotifications = "restAlertAsked"
    static let allowsDiagnostics = "allowsDiagnostics"
    static let diagnosticsVersion = "diagnosticsVersion"
    static let storeCountry = "storeCountry"
    static let weightUnit = "weightUnit"
    static let trainingReminder = "trainingReminder"
    /// The key iOS uses for the language of one app.
    static let appLanguages = "AppleLanguages"
}
