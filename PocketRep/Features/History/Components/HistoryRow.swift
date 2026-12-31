import SwiftUI

struct HistoryRow: View {
    let title: Text
    let detail: Text

    var body: some View {
        HStack(spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                title.font(Typography.rowTitle)
                detail.font(Typography.rowDetail.monospacedDigit()).captionColor()
            }
            Spacer()
            Image(systemName: Icon.opensDetail).font(Typography.caption).captionColor().accessibilityHidden(true)
        }
        .padding(.vertical, Spacing.small)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
