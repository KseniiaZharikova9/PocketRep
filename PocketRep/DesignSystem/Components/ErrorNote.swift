import SwiftUI

/// A symbol goes with the colour, so the meaning does not depend on seeing red.
struct ErrorNote: View {
    let text: LocalizedStringResource

    var body: some View {
        Label(text, systemImage: Icon.error)
            .font(Typography.caption)
            .foregroundStyle(Palette.error)
    }
}
