import SwiftUI

/// Capsules that wrap to the next line. Works for one choice or several.
struct ChipGroup<Option: Hashable>: View {
    let options: [Option]
    let title: (Option) -> LocalizedStringResource
    let isSelected: (Option) -> Bool
    /// Only for chips the tap tests look for.
    var elementID: ((Option) -> ElementID)?
    let onTap: (Option) -> Void

    var body: some View {
        FlowLayout(spacing: Spacing.small) {
            ForEach(options, id: \.self) { option in
                Button {
                    onTap(option)
                } label: {
                    ChipLabel(title: title(option), isSelected: isSelected(option))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected(option) ? .isSelected : [])
                .accessibilityIdentifier(elementID?(option).name ?? "")
            }
        }
        .sensoryFeedback(.selection, trigger: options.map(isSelected))
    }
}

/// The selected chip also has a checkmark, so the choice does not depend on brightness alone.
private struct ChipLabel: View {
    let title: LocalizedStringResource
    let isSelected: Bool

    var body: some View {
        HStack(spacing: Spacing.small) {
            if isSelected { Image(systemName: Icon.selected).accessibilityHidden(true) }
            Text(title)
        }
        .font(Typography.rowDetail.weight(.medium))
        .padding(.horizontal, Spacing.large)
        .padding(.vertical, Spacing.small)
        .frame(minHeight: TouchTarget.minimum)
        .foregroundStyle(isSelected ? Palette.onAccent : Color.accentColor)
        .background(isSelected ? Color.accentColor : Palette.control, in: .rect(cornerRadius: TouchTarget.minimum / 2))
        .contentShape(.rect)
    }
}
