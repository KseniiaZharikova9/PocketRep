import SwiftUI

struct PlanSettingsView: View {
    @State private var model: PlanSettingsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    init(model: @autoclosure @escaping () -> PlanSettingsViewModel) { _model = State(initialValue: model()) }

    var body: some View {
        NavigationStack {
            CardScreen {
                CardSection(title: .onboardingGoal) {
                    ChipGroup(
                        options: Goal.allCases, title: \.title, isSelected: { model.profile.goal == $0 }, onTap: { model.profile.goal = $0 }
                    )
                }
                CardSection(title: .onboardingExperience) {
                    ChipGroup(
                        options: Experience.allCases, title: \.title,
                        isSelected: { model.profile.experience == $0 }, onTap: { model.profile.experience = $0 })
                }
                CardSection(title: .onboardingDaysPerWeek) {
                    ChipGroup(
                        options: UserProfile.daysChoices, title: { .onboardingDayCount(days: $0) },
                        isSelected: { model.profile.daysPerWeek == $0 }, elementID: ElementID.daysChoice,
                        onTap: { model.profile.daysPerWeek = $0 })
                }
                SplitQuestion(profile: $model.profile)
                CardSection(title: .onboardingAreasToProtect) {
                    ChipGroup(
                        options: Limitation.allCases, title: \.title,
                        isSelected: model.profile.limitations.contains, onTap: { model.toggle($0) })
                }
                VStack(spacing: Spacing.small) {
                    WheelRow(title: .onboardingBirthYear, values: model.birthYears, selection: $model.birthYear) {
                        Units.year($0, locale: locale)
                    }
                    Divider()
                    WheelRow(title: .onboardingWeight, values: UserProfile.weightChoices, selection: $model.profile.weightKg) {
                        Units.kilograms($0, locale: locale)
                    }
                }
                .card()
                if let preview = model.preview {
                    PlanChangeSummary(changes: model.changes, before: model.plan, after: preview, catalog: model.catalog)
                } else if !model.changes.isEmpty {
                    ErrorNote(text: .changeImpossible)
                }
            }
            .bottomAction {
                Button(.changeApply) { Task { if await model.apply() { dismiss() } } }
                    .primaryActionStyle()
                    .disabled(model.isSaving || model.preview == nil)
            }
            .screenTitle(.planChange)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }
                }
            }
        }
    }
}
