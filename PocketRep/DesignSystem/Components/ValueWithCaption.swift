import SwiftUI

/// A number that leads, with a small caption under it.
struct ValueWithCaption: View {
    let value: String
    let caption: LocalizedStringResource
    var font = Typography.value

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(value).font(font)
            Text(caption).font(Typography.caption).captionColor()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
