import SwiftUI

/// All sets of the exercise, each with its own weight and repetitions.
/// The circle marks a set, and the rest of the row opens its numbers.
struct SetList: View {
    let entry: WorkoutEntry
    let currentID: WorkoutDraft.Row.ID?
    let onOpen: (WorkoutDraft.Row.ID) -> Void
    let onMark: (WorkoutDraft.Row.ID) -> Void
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
        return HStack(spacing: 0) {
            Button {
                onOpen(set.id)
            } label: {
                SetRow(
                    name: SetText.name(number: set.id, isWarmUp: set.isWarmUp), text: text.line(count: set.count, weightKg: set.weightKg),
                    spoken: state.string(in: locale), isCurrent: isCurrent
                )
                .fontWeight(isCurrent ? .semibold : nil)
                .padding(.leading, Spacing.large)
                .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(.workoutHintOpen))
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
            .elementID(.set(set.id))
            mark(set)
        }
        .background {
            if isCurrent { RoundedRectangle(cornerRadius: CornerRadius.tile).fill(Palette.control).strokeBorder(Color.accentColor) }
        }
    }

    private func mark(_ set: WorkoutDraft.Row) -> some View {
        let symbol = Image(systemName: set.isDone ? Icon.done : Icon.notDone).font(Typography.sectionTitle)
        return Button {
            onMark(set.id)
        } label: {
            Group { if set.isDone { symbol.guideColor() } else { symbol } }
                .frame(width: TouchTarget.comfortable, height: TouchTarget.minimum)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(set.isDone ? .workoutHintUndo : .workoutSetDone))
        .accessibilityValue(Text(SetText.name(number: set.id, isWarmUp: set.isWarmUp)))
        .elementID(.mark(set.id))
    }
}
