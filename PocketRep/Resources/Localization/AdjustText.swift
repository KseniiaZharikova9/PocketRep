import Foundation

extension AdjustTopic {
    var title: LocalizedStringResource {
        switch self {
        case .time: .adjustTopicTime
        case .sore: .adjustTopicSore
        case .tired: .adjustTopicTired
        case .ill: .adjustTopicIll
        case .hurts: .adjustTopicHurts
        case .weight: .adjustTopicWeight
        case .swap: .adjustTopicSwap
        case .focus: .adjustTopicFocus
        case .week: .adjustTopicWeek
        }
    }
}

extension AdjustOption {
    var title: LocalizedStringResource {
        switch self {
        case .shorter(let minutes): .adjustMinutes(minutes: minutes)
        case .sore(.legs): .adjustLegs
        case .sore(.upperBody): .adjustUpperBody
        case .tired: .adjustTopicTired
        case .stillIll: .adjustStillIll
        case .recovered: .adjustRecovered
        case .tooEasy: .adjustTooEasy
        case .tooHard: .adjustTooHard
        case .hurts(let area): area.title
        case .swap: .adjustTopicSwap
        case .focus(let muscle): muscle.title
        case .skip: .adjustSkipOnce
        case .lighten: .adjustLightenOnce
        }
    }
}

extension AdjustNote {
    var text: LocalizedStringResource {
        switch self {
        case .restNow: .adjustRestNow
        case .pain: .advicePain
        case .alreadyDone: .adviceAlreadyDone
        case .alreadyProtected: .adjustAlreadyProtected
        case .noEffect: .adjustNoEffect
        case .notPossible: .adviceNotPossible
        case .noHeavier: .adviceNoHeavier
        case .nothingToLower: .adjustNothingToLower
        case .setDuringWorkout: .adjustSetInSession
        case .trainedLater(let day): .adjustTrainedLater(day: day)
        case .firstSetTells: .adjustFirstSetTells
        case .easyOnPurpose: .adjustEasyOnPurpose
        case .harderExercise: .adjustHarderExercise
        case .fewerReps: .adjustFewerReps
        case .shorterRest: .adjustShorterRest
        case .oneExerciseLeft: .adjustOneExerciseLeft
        case .thighsGetLess: .adjustThighsGetLess
        case .careful: .adjustCareful
        case .noOtherExercise: .adjustNoOtherExercise
        case .focusTooEarly: .adjustFocusTooEarly
        case .focusNotInWeek: .adjustFocusNotInWeek
        case .focusFull: .adjustFocusFull
        }
    }
}
