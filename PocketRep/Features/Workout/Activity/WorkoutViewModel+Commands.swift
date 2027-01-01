import Foundation

extension WorkoutViewModel {
    /// Does what a button on the Lock Screen asks for, with the same functions as the screen.
    /// - Parameter stepID: what the button was shown for. A late or a second tap belongs to an earlier step and is ignored.
    func perform(_ command: WorkoutCommand, stepID: String, locale: Locale) async {
        switch command {
        case .pause: return pause()
        case .resume: return resume()
        default: break
        }
        guard WorkoutActivityContent(workout: self, locale: locale).state.step.id == stepID else {
            // The rest was just over, or the user went on in the app: show what is true now.
            return refreshActivity()
        }
        switch command {
        case .startWalk: startWalk()
        case .finishWalk: endWalk(.done)
        case .skipWalk: endWalk(.skipped)
        case .completeSet:
            if correctsDoneSet { closeSet() }
            completeSet()
        case .nextExercise: goToNext()
        case .extendRest: extendRest()
        case .skipRest: endRest()
        case .answerFirstSet(let answer): if let answer = FirstSetAnswer(rawValue: answer) { self.answer(answer) }
        case .answerRepsInReserve(let answer): if let answer = RepsInReserveAnswer(rawValue: answer) { self.answer(answer) }
        case .finishWorkout: await finish()
        case .pause, .resume: break
        }
    }
}
