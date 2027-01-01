enum PrivacyConstants {
    /// Raise it when the privacy policy names something new that is sent. A yes to less is then asked again.
    static let diagnosticsVersion = 1
    /// A yes from before the version was saved belongs to this one.
    static let firstDiagnosticsVersion = 1

    static let policyAddresses: [AppLanguage: String] = [
        .english: "https://github.com/KseniiaZharikova9/PocketRep/blob/main/PRIVACY.md",
        .russian: "https://github.com/KseniiaZharikova9/PocketRep/blob/main/PRIVACY.ru.md",
    ]
    /// Kazakhstan and Turkmenistan want personal data of their citizens kept inside the country, and Sentry has no servers there.
    static let countriesWithoutDiagnostics: Set<String> = ["KAZ", "TKM"]
}
