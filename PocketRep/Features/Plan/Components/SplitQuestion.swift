import SwiftUI

/// Only asked when there is a choice, and only in the plan settings. A new user gets the recommended one.
struct SplitQuestion: View {
    @Binding var profile: UserProfile

    var body: some View {
        let choices = TrainingSplit.choices(daysPerWeek: profile.daysPerWeek)
        if choices.count > 1 {
            CardSection(title: .splitTitle) {
                ChipGroup(options: choices, title: \.title, isSelected: { profile.split == $0 }, onTap: { profile.preferredSplit = $0 })
                Note(text: RuleID.splitEqual.reason)
            }
        }
    }
}
