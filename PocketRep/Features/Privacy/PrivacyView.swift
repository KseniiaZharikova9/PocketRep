import SwiftUI

/// Where the data is, and the switch for the diagnostics.
struct PrivacyView: View {
    @Environment(DiagnosticsService.self) private var diagnostics

    var body: some View {
        CardScreen {
            Text(.privacyOnDevice).font(Typography.rowTitle).card()
            if diagnostics.isAvailable {
                Toggle(isOn: isAllowed) { Text(.diagnosticsAllow).font(Typography.rowTitle) }
                    .tint(Palette.switchOn)
                    .elementID(.diagnosticsSwitch)
                    .card()
                Note(text: .diagnosticsMessage)
                DiagnosticsFacts()
            } else {
                Text(.privacyNothingSent).font(Typography.rowDetail).card()
                PrivacyPolicyLink()
            }
        }
        .screenTitle(.privacyTitle)
        .navigationBarTitleDisplayMode(.inline)
        .logsScreen(.privacy)
    }

    private var isAllowed: Binding<Bool> {
        Binding {
            diagnostics.isAllowed == true
        } set: {
            diagnostics.answer($0)
        }
    }
}
