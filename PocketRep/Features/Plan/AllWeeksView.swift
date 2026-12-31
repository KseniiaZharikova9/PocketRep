import SwiftUI

/// Every week of the block with its workouts and what is done.
struct AllWeeksView: View {
    let store: TrainingStore
    let workoutBuilder: NextWorkoutBuilder
    let onOpen: (PlanRoute) -> Void

    var body: some View {
        let progress = store.progress
        CardScreen {
            Text(.planBlock(block: progress.block)).font(Typography.cardTitle).captionColor()
            ForEach(1...PlanConstants.weeksInTrainingBlock, id: \.self) { week in
                VStack(alignment: .leading, spacing: Spacing.small) {
                    Text(.planWeek(week: week)).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
                    if workoutBuilder.blocks.loadReduction(week: week, plan: store.plan) != nil { Note(text: .planWeekLighter) }
                    WeekCard(block: progress.block, week: week, workouts: progress.workouts(week: week), onOpen: onOpen) {
                        workoutBuilder.preview($0, week: week, plan: store.plan)
                    }
                }
            }
        }
        .screenTitle(.planAllWeeks)
        .navigationBarTitleDisplayMode(.inline)
    }
}
