import SwiftUI

/// Full body or in parts. With very few or many days only one of them fits, and the card says so.
struct SplitQuestion: View {
    @Binding var profile: UserProfile

    var body: some View {
        let choices = TrainingSplit.choices(daysPerWeek: profile.daysPerWeek)
        CardSection(title: .splitTitle) {
            ChipGroup(
                options: choices, title: \.title, isSelected: { profile.split == $0 }, elementID: { .splitChoice($0.rawValue) },
                onTap: { profile.preferredSplit = $0 })
            Note(text: choices.count > 1 ? RuleID.splitEqual.reason : RuleID.splitByDays.reason)
        }
    }
}
