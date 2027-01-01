import SwiftUI

/// A number that leads, with a small caption under it.
struct ValueWithCaption: View {
    let value: String
    let caption: LocalizedStringResource
    var font = Typography.value
    /// Adds the small arrow of a row that leads to another screen.
    var opensDetail = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(value).font(font)
            HStack(spacing: Spacing.xSmall) {
                Text(caption).captionColor()
                if opensDetail { Image(systemName: Icon.opensDetail).guideColor().accessibilityHidden(true) }
            }
            .font(Typography.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
