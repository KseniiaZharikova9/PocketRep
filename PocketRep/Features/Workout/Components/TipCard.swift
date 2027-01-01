import SwiftUI

struct TipText: View {
    let tip: Tip

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(tip.title).fontWeight(.semibold)
            Text(tip.rule.reason).captionColor()
        }
        .font(Typography.rowDetail)
        .accessibilityElement(children: .combine)
    }
}

/// One new thing per workout. It needs no answer: after this workout it is under the technique.
struct TipCard: View {
    let tip: Tip

    var body: some View { TipText(tip: tip).card() }
}
