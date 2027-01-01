import SwiftUI

/// Asks once whether diagnostics may be sent. Nothing is sent before a yes.
struct DiagnosticsQuestionView: View {
    let onAnswer: (Bool) -> Void

    var body: some View {
        NavigationStack {
            CardScreen {
                Text(.diagnosticsMessage).font(Typography.rowTitle)
                DiagnosticsFacts()
                Note(text: .diagnosticsChangeLater)
            }
            .screenTitle(.diagnosticsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .bottomAction {
                Button(.diagnosticsAllow) { onAnswer(true) }.primaryActionStyle().elementID(.allowDiagnostics)
                Button(.diagnosticsDecline) { onAnswer(false) }.secondaryActionStyle().elementID(.declineDiagnostics)
            }
        }
    }
}
