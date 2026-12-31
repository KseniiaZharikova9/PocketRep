import SwiftUI

/// Says once why the plan looks different.
struct GymPlanCard: View {
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.todayGymPlan).font(Typography.rowTitle)
            Button(.todayGymPlanClose, action: onClose).secondaryActionStyle()
        }
        .card()
    }
}
