import SwiftUI

struct OnboardingStepView: View {
    let step: OnboardingStep
    @Environment(\.locale) private var locale
    @Bindable var model: OnboardingViewModel
    let onFinish: () async -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        CardScreen {
            StepProgress(step: step)
            switch step {
            case .aboutYou: AboutYouQuestions(model: model)
            case .training: TrainingQuestions(profile: $model.profile)
            case .setup: SetupQuestions(model: model)
            }
            // At accessibility sizes a pinned bar would cover half the screen, so the action ends the page instead.
            if dynamicTypeSize.isAccessibilitySize { action }
        }
        .bottomAction {
            if !dynamicTypeSize.isAccessibilitySize { action }
        }
        .screenTitle(step.title)
        .navigationBarTitleDisplayMode(.large)
    }

    private var action: some View {
        VStack(spacing: Spacing.medium) {
            if let error = model.error { ErrorNote(text: error.message(in: locale)) }
            Button(step.next == nil ? .onboardingCreate : .onboardingContinue) {
                Task { await onFinish() }
            }
            .primaryActionStyle()
            .disabled(model.isGenerating)
            .elementID(step.next == nil ? .createPlan : .nextStep)
        }
    }
}

private struct AboutYouQuestions: View {
    @Environment(\.locale) private var locale
    @Bindable var model: OnboardingViewModel

    var body: some View {
        CardSection(title: .onboardingSex) {
            ChipGroup(options: Sex.allCases, title: \.title, isSelected: { model.profile.sex == $0 }, onTap: { model.profile.sex = $0 })
            Note(text: .onboardingSexHelp)
        }
        VStack(spacing: Spacing.small) {
            WheelRow(title: .onboardingAge, values: UserProfile.ageChoices, selection: $model.profile.age) {
                Units.number($0, locale: locale)
            }
            Divider()
            WheelRow(title: .onboardingHeight, values: UserProfile.heightChoices, selection: $model.profile.heightCm) {
                Units.centimeters($0, locale: locale)
            }
            Divider()
            WheelRow(title: .onboardingWeight, values: UserProfile.weightChoices, selection: $model.profile.weightKg) {
                Units.kilograms($0, locale: locale)
            }
        }
        .card()
    }
}

private struct TrainingQuestions: View {
    @Binding var profile: UserProfile

    var body: some View {
        CardSection(title: .onboardingGoal) {
            ChipGroup(options: Goal.allCases, title: \.title, isSelected: { profile.goal == $0 }, onTap: { profile.goal = $0 })
        }
        CardSection(title: .onboardingExperience) {
            ChipGroup(
                options: Experience.allCases, title: \.title,
                isSelected: { profile.experience == $0 }, onTap: { profile.experience = $0 })
        }
        CardSection(title: .onboardingDaysPerWeek) {
            ChipGroup(
                options: UserProfile.daysChoices, title: { .onboardingDayCount(days: $0) },
                isSelected: { profile.daysPerWeek == $0 }, onTap: { profile.daysPerWeek = $0 })
        }
        SplitQuestion(profile: $profile)
    }
}

private struct SetupQuestions: View {
    @Bindable var model: OnboardingViewModel

    var body: some View {
        CardSection(title: .onboardingAreasToProtect) {
            ChipGroup(
                options: Limitation.allCases, title: \.title,
                isSelected: model.profile.limitations.contains, onTap: { model.toggle($0) })
        }
        Note(text: .safetyAskDoctor)
    }
}
