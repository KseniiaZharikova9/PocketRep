import SwiftUI

/// What is sent and what never is. The same words in the question and in the settings.
struct DiagnosticsFacts: View {
    var body: some View {
        CardSection(title: .diagnosticsSentTitle) { Text(.diagnosticsSent).font(Typography.rowDetail) }
        CardSection(title: .diagnosticsNeverSentTitle) { Text(.diagnosticsNeverSent).font(Typography.rowDetail) }
        PrivacyPolicyLink()
    }
}

struct PrivacyPolicyLink: View {
    var body: some View {
        if let url = URL(string: PrivacyConstants.policyAddress) {
            Link(destination: url) {
                Text(.privacyPolicy).underline().frame(minHeight: TouchTarget.minimum)
            }
            .font(Typography.caption)
        }
    }
}
