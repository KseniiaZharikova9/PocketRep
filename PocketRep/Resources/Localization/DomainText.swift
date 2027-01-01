import Foundation

/// Display names for the profile choices and training terms. A new case will not compile without one.

extension Sex {
    var title: LocalizedStringResource {
        switch self {
        case .female: .sexFemale
        case .male: .sexMale
        }
    }
}

extension Goal {
    var title: LocalizedStringResource {
        switch self {
        case .technique: .goalTechnique
        case .muscle: .goalMuscle
        case .strength: .goalStrength
        }
    }
}

extension Experience {
    var title: LocalizedStringResource {
        switch self {
        case .beginner: .experienceBeginner
        case .intermediate: .experienceIntermediate
        case .advanced: .experienceAdvanced
        }
    }
}

extension Equipment {
    var title: LocalizedStringResource {
        switch self {
        case .bodyweight: .equipmentBodyweight
        case .dumbbells: .equipmentDumbbells
        case .barbell: .equipmentBarbell
        case .machine: .equipmentMachine
        case .cable: .equipmentCable
        }
    }
}

extension Limitation {
    var title: LocalizedStringResource {
        switch self {
        case .knee: .limitationKnee
        case .lowerBack: .limitationLowerBack
        case .shoulder: .limitationShoulder
        }
    }
}

extension MuscleGroup {
    var title: LocalizedStringResource {
        switch self {
        case .quads: .muscleQuads
        case .posteriorChain: .musclePosteriorChain
        case .chest: .muscleChest
        case .back: .muscleBack
        case .shoulders: .muscleShoulders
        case .core: .muscleCore
        case .arms: .muscleArms
        case .calves: .muscleCalves
        case .adductors: .muscleAdductors
        }
    }
}

extension DayFocus {
    var title: LocalizedStringResource {
        switch self {
        case .fullBody: .dayFocusFullBody
        case .upperBody: .dayFocusUpperBody
        case .lowerBody: .dayFocusLowerBody
        }
    }
}

extension OnboardingStep {
    var title: LocalizedStringResource {
        switch self {
        case .aboutYou: .onboardingStepAboutYou
        case .training: .onboardingStepTraining
        case .setup: .onboardingStepSetup
        }
    }
}

extension Effort {
    var title: LocalizedStringResource {
        switch self {
        case .easy: .effortEasy
        case .right: .effortRight
        case .hard: .effortHard
        }
    }
}

extension WeightSuggestion.Reason {
    var text: LocalizedStringResource {
        switch self {
        case .firstTime: .progressionFirstTime
        case .emptyBar: .progressionEmptyBar
        case .lessHelp: .progressionLessHelp
        case .moreHelp: .progressionMoreHelp
        case .addWeight: .progressionAddWeight
        case .addReps: .progressionAddReps
        case .onceMore: .progressionOnceMore
        case .easyReturn: .progressionEasyReturn
        case .afterBreak: .progressionAfterBreak
        case .easierToday: .progressionEasierToday
        case .tryAgain: .progressionTryAgain
        case .lowerWeight: .progressionLowerWeight
        case .feltHard: .progressionFeltHard
        case .lighterWeek: .progressionLighterWeek
        case .atTheTop: .progressionAtTheTop
        case .lighterStart: .progressionLighterStart
        }
    }
}

extension FirstSetAnswer {
    var title: LocalizedStringResource {
        switch self {
        case .zeroToOne: .repsLeftZeroToOne
        case .twoToThree: .repsLeftTwoToThree
        case .fourToFive: .repsLeftFourToFive
        case .sixOrMore: .repsLeftSixOrMore
        }
    }

    /// What the app did with the answer.
    func result(isHelp: Bool) -> LocalizedStringResource {
        switch self {
        case .zeroToOne: isHelp ? .repsLeftResultMoreHelp : .repsLeftResultLower
        case .twoToThree: .repsLeftResultKeep
        case .fourToFive, .sixOrMore: isHelp ? .repsLeftResultLessHelp : .repsLeftResultRaise
        }
    }
}

extension WorkoutViewModel.WeightNote {
    func text(_ locale: Locale) -> LocalizedStringResource {
        switch self {
        case .lighterBar: .workoutLighterBar(bar: LoadText.emptyBar(locale))
        case .noWeight: .workoutNoWeight
        case .noHelp: .workoutNoHelp
        }
    }
}

extension AppLanguage {
    var title: LocalizedStringResource {
        switch self {
        case .english: .languageEnglish
        case .russian: .languageRussian
        }
    }
}

extension WeightUnit {
    var title: LocalizedStringResource {
        switch self {
        case .kilograms: .unitKilograms
        case .pounds: .unitPounds
        }
    }
}

extension Weekday {
    var title: LocalizedStringResource {
        switch self {
        case .monday: .weekdayMonday
        case .tuesday: .weekdayTuesday
        case .wednesday: .weekdayWednesday
        case .thursday: .weekdayThursday
        case .friday: .weekdayFriday
        case .saturday: .weekdaySaturday
        case .sunday: .weekdaySunday
        }
    }
}
