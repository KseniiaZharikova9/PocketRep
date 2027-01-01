import SwiftUI

/// Asks once whether diagnostics may be sent. Nothing is sent before a yes.
struct DiagnosticsQuestionView: View {
    let onAnswer: (Bool) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            CardScreen {
                Text(.diagnosticsMessage).font(Typography.rowTitle)
                DiagnosticsFacts()
                Note(text: .diagnosticsChangeLater)
                // Large buttons in a fixed place would cover the text.
                if dynamicTypeSize.isAccessibilitySize { answers }
            }
            .screenTitle(.diagnosticsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .bottomAction {
                if !dynamicTypeSize.isAccessibilitySize { answers }
            }
        }
    }

    @ViewBuilder private var answers: some View {
        Button(.diagnosticsAllow) { onAnswer(true) }.primaryActionStyle().elementID(.allowDiagnostics)
        Button(.diagnosticsDecline) { onAnswer(false) }.secondaryActionStyle().solidCapsule().elementID(.declineDiagnostics)
    }
}
