import Observation

/// The questions, in order. The welcome screen comes before them.
enum OnboardingStep: Int, CaseIterable, Hashable {
    case aboutYou, training, setup

    var number: Int { rawValue + 1 }
    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }
}
