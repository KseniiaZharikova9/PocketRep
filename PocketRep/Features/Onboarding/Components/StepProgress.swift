import SwiftUI

struct StepProgress: View {
    let step: OnboardingStep

    var body: some View {
        let total = OnboardingStep.allCases.count
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(.onboardingProgress(step: step.number, total: total))
                .font(Typography.caption)
                .foregroundStyle(Palette.caption)
            ProgressView(value: Double(step.number), total: Double(total)).accessibilityHidden(true)
        }
        .padding(.bottom, Spacing.small)
    }
}
