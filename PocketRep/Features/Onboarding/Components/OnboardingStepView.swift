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
            case .training: TrainingQuestions(model: model)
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
            Button {
                Task { await onFinish() }
            } label: {
                if model.isGenerating {
                    HStack(spacing: Spacing.small) {
                        ProgressView()
                        Text(.onboardingCreating)
                    }
                } else {
                    Text(step.next == nil ? .onboardingCreate : .onboardingContinue)
                }
            }
            .primaryActionStyle()
            .disabled(model.isGenerating || !model.isComplete(step))
            .elementID(step.next == nil ? .createPlan : .nextStep)
        }
    }
}

private struct AboutYouQuestions: View {
    @Environment(\.locale) private var locale
    @Bindable var model: OnboardingViewModel

    var body: some View {
        CardSection(title: .onboardingSex) {
            ChipGroup(
                options: Sex.allCases, title: \.title, isSelected: { model.sex == $0 }, elementID: { .sexChoice($0.rawValue) },
                onTap: model.choose)
            Note(text: .onboardingSexHelp)
        }
        VStack(spacing: Spacing.small) {
            WheelRow(
                title: .onboardingAge, values: UserProfile.ageChoices, selection: $model.profile.age,
                isChosen: model.answered.contains(.age),
                onChosen: { model.confirm(.age) }
            ) {
                Units.number($0, locale: locale)
            }
            .elementID(.ageRow)
            Divider()
            WheelRow(
                title: .onboardingHeight, values: UserProfile.heightChoices, selection: $model.profile.heightCm,
                isChosen: model.answered.contains(.height), onChosen: { model.confirm(.height) }
            ) {
                Units.centimeters($0, locale: locale)
            }
            .elementID(.heightRow)
            Divider()
            WeightRow(
                title: .onboardingWeight, kilograms: $model.profile.weightKg, isChosen: model.answered.contains(.weight),
                onChosen: { model.confirm(.weight) }
            )
            .elementID(.weightRow)
        }
        .card()
    }
}

private struct TrainingQuestions: View {
    @Bindable var model: OnboardingViewModel

    var body: some View {
        CardSection(title: .onboardingGoal) {
            ChipGroup(
                options: Goal.allCases, title: \.title, isSelected: { model.goal == $0 },
                elementID: { .goalChoice($0.rawValue) }, onTap: model.choose)
        }
        CardSection(title: .onboardingExperience) {
            ChipGroup(
                options: Experience.allCases, title: \.title,
                isSelected: { model.experience == $0 }, elementID: { .experienceChoice($0.rawValue) }, onTap: model.choose)
        }
        CardSection(title: .onboardingDaysPerWeek) {
            ChipGroup(
                options: UserProfile.daysChoices, title: { .onboardingDayCount(days: $0) },
                isSelected: { model.profile.daysPerWeek == $0 }, onTap: { model.profile.daysPerWeek = $0 })
        }
        SplitQuestion(profile: $model.profile)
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
