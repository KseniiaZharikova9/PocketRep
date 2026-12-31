import SwiftUI

/// Only asked when there is a choice.
struct SplitQuestion: View {
    @Binding var profile: UserProfile

    var body: some View {
        let choices = TrainingSplit.choices(daysPerWeek: profile.daysPerWeek)
        CardSection(title: .splitTitle) {
            ChipGroup(options: choices, title: \.title, isSelected: { profile.split == $0 }, onTap: { profile.preferredSplit = $0 })
            Note(text: choices.count > 1 ? RuleID.splitEqual.reason : RuleID.splitByDays.reason)
        }
    }
}
