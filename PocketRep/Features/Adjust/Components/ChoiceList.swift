import SwiftUI

/// Rows in one card. Each leads one step further, and none changes anything.
struct ChoiceList<Choice: Hashable>: View {
    let choices: [Choice]
    let title: (Choice) -> LocalizedStringResource
    let elementID: (Choice) -> ElementID
    let onTap: (Choice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(choices, id: \.self) { choice in
                if choice != choices.first { Divider() }
                Button {
                    onTap(choice)
                } label: {
                    HStack(spacing: Spacing.medium) {
                        Text(title(choice)).font(Typography.rowTitle).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: Icon.opensDetail).font(Typography.caption).captionColor().accessibilityHidden(true)
                    }
                    .frame(minHeight: TouchTarget.comfortable)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .elementID(elementID(choice))
            }
        }
        .padding(.vertical, -Spacing.small)
        .card()
    }
}
