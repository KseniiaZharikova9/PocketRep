import SwiftUI

/// Quiet text inside or between cards.
struct Note: View {
    let text: LocalizedStringResource

    var body: some View {
        Text(text)
            .font(Typography.caption)
            .captionColor()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
