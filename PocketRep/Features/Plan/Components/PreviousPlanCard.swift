import SwiftUI

/// Offers the plan that was set aside last.
struct PreviousPlanCard: View {
    let text: LocalizedStringResource
    let onBringBack: () async -> Void
    @State private var isWorking = false

    var body: some View {
        CardSection(title: .earlierPlanTitle) {
            Note(text: text)
            Button(.earlierPlanBringBack) {
                Task {
                    isWorking = true
                    await onBringBack()
                    isWorking = false
                }
            }
            .secondaryActionStyle()
            .disabled(isWorking)
            .elementID(.bringBack)
        }
    }
}
