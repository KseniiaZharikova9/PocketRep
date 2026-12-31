import SwiftUI

/// Opens the ready answers. A workout in progress has to be finished first.
struct AdjustButton: View {
    let isBlocked: Bool
    let onOpen: () -> Void

    var body: some View {
        Button(.adjustTitle, systemImage: Icon.edit, action: onOpen)
            .secondaryActionStyle()
            .disabled(isBlocked)
            .elementID(.adjust)
        if isBlocked { Note(text: .planChangeBlocked) }
    }
}
