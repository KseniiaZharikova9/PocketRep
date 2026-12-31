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

/// One new thing per workout.
struct TipCard: View {
    let tip: Tip
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            TipText(tip: tip)
            Button(.todayGymPlanClose, action: onClose).secondaryActionStyle()
        }
        .card()
    }
}
