import SwiftUI

/// All sets of the exercise, each with its own weight and repetitions.
struct SetList: View {
    let entry: WorkoutEntry
    let currentID: WorkoutDraft.Row.ID?
    let onTap: (WorkoutDraft.Row) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            ForEach(entry.sets) { row($0) }
        }
        .background(Palette.card, in: .rect(cornerRadius: CornerRadius.tile))
    }

    private func row(_ set: WorkoutDraft.Row) -> some View {
        let isCurrent = set.id == currentID, text = SetText(entry.exercise, locale: locale)
        let spoken = text.spoken(count: set.count, weightKg: set.weightKg)
        let state: LocalizedStringResource = set.isDone ? .workoutStateDone(summary: spoken) : .workoutStateNotDone(summary: spoken)
        return Button {
            onTap(set)
        } label: {
            SetRow(
                name: SetText.name(number: set.id, isWarmUp: set.isWarmUp), text: text.line(count: set.count, weightKg: set.weightKg),
                spoken: state.string(in: locale), isCurrent: isCurrent
            ) {
                if set.isDone {
                    Image(systemName: Icon.done).font(Typography.sectionTitle).guideColor()
                } else {
                    Image(systemName: Icon.notDone).font(Typography.sectionTitle)
                }
            }
            .fontWeight(isCurrent ? .semibold : nil)
            .padding(.horizontal, Spacing.large)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
            .background {
                if isCurrent { RoundedRectangle(cornerRadius: CornerRadius.tile).fill(Palette.control).strokeBorder(Color.accentColor) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(set.isDone ? .workoutHintUndo : .workoutHintOpen))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .elementID(.set(set.id))
    }
}
