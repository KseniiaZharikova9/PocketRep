import AVFoundation
import SwiftUI

/// The demo with its one key cue. The clip has the same flat background, so its edges do not show.
struct DemoCard<Details: View>: View {
    let exercise: Exercise
    /// During an exercise the cue moves to the technique, and the clip stays.
    var showsCue = true
    @ViewBuilder let details: Details
    @Environment(\.protectedAreas) private var protectedAreas

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ExerciseDemoView(exercise: exercise)
            VStack(alignment: .leading, spacing: Spacing.large) {
                if showsCue, let cue = exercise.cue(for: protectedAreas) { Text(cue).font(Typography.rowDetail).captionColor() }
                details
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.card)
            .padding(.vertical, Spacing.medium)
        }
        .background(Palette.demoBackdrop)
        .clipShape(.rect(cornerRadius: CornerRadius.card))
    }
}
