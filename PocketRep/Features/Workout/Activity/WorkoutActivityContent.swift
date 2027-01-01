import Foundation

/// The workout in the words and buttons of the Lock Screen. It asks the view model, so both always offer the same.
@MainActor
struct WorkoutActivityContent {
    typealias Step = WorkoutActivityAttributes.Step
    typealias Button = WorkoutActivityAttributes.Button
    typealias State = WorkoutActivityAttributes.ContentState

    let workout: WorkoutViewModel
    let locale: Locale

    var state: State {
        let timer = timer
        return State(
            step: timer == nil ? stepWithoutTimer : stepWithTimer, timer: timer, stepAfterTimer: timer == nil ? nil : stepWithoutTimer,
            clockStart: workout.clockStart, pausedAt: workout.pausedAt, pauseButton: pauseButton, localeIdentifier: locale.identifier)
    }

    var finished: State {
        let title = text(.activityFinished)
        return State(
            step: Step(id: "finished", picture: .finished, caption: text(.activityWorkout), title: title, detail: nil, short: ""),
            timer: nil, stepAfterTimer: nil, clockStart: workout.clockStart, pausedAt: nil, pauseButton: nil,
            localeIdentifier: locale.identifier)
    }

    // MARK: What counts down

    private var timer: WorkoutActivityAttributes.Timer? {
        if let walk = workout.walk {
            guard let start = walk.startedAt, let end = walk.endsAt, end > workout.clockNow else { return nil }
            return .init(start: start, end: end)
        }
        return workout.restEndsAt.map { .init(start: min(workout.clockNow, $0), end: $0) }
    }

    private var stepWithTimer: Step {
        if let walk = workout.walk { return walkStep(walk) }
        return question ?? restStep
    }

    private var stepWithoutTimer: Step {
        if let walk = workout.walk { return walkStep(walk) }
        // The answer changes the weight of the next set, so it has to come first. The other question can be left out.
        if workout.asksFirstSetAnswer, let question { return question }
        return workout.currentSet == nil ? doneStep : setStep
    }

    // MARK: Steps

    private func walkStep(_ walk: WalkState) -> Step {
        let minutes = Units.minutes(walk.walk.minutes, locale: locale), isStarted = walk.startedAt != nil
        return Step(
            id: id("walk.\(walk.place.rawValue).\(isStarted)"), picture: .walk, caption: text(.walkOnTreadmill),
            title: text(walk.place.title),
            detail: text(.activityWalk(minutes: minutes, speed: Units.speed(walk.walk.speedKmh, locale: locale))), short: minutes,
            mainButton: isStarted ? button(.finishWalk, .walkDone) : button(.startWalk, .walkStart),
            otherButtons: [button(.skipWalk, .walkSkip)])
    }

    private var setStep: Step {
        Step(
            id: id("set"), picture: picture, caption: progress, title: exerciseName, detail: nextSet, short: setNumber,
            mainButton: button(.completeSet, .workoutSetDone),
            otherButtons: workout.nextIndex == nil ? [] : [button(.nextExercise, .workoutSkipExercise)])
    }

    /// After a short rest the system can show this a little too long, so the main button also fits once the time is over.
    private var restStep: Step {
        let isExerciseDone = workout.current?.isDone == true && workout.nextIndex != nil
        return Step(
            id: id("rest"), picture: picture, caption: text(.workoutRest), title: exerciseName,
            detail: isExerciseDone ? nextExercise : nextSet, short: setNumber,
            mainButton: isExerciseDone ? button(.nextExercise, .workoutNext) : button(.skipRest, .activityNextSet),
            otherButtons: [button(.extendRest, .workoutExtendRest(seconds: WorkoutConstants.restExtensionInSeconds))])
    }

    /// All sets of this exercise are done.
    private var doneStep: Step {
        let isLast = workout.nextIndex == nil
        return Step(
            id: id("done"), picture: picture, caption: progress, title: exerciseName,
            detail: isLast ? text(.activityAllDone) : nextExercise, short: setNumber,
            mainButton: isLast ? button(.finishWorkout, .workoutFinish) : button(.nextExercise, .workoutNext))
    }

    private var question: Step? {
        let answers: [Button]
        if workout.asksFirstSetAnswer {
            answers = FirstSetAnswer.allCases.map { button(.answerFirstSet($0.rawValue), $0 == .sixOrMore ? .activitySixOrMore : $0.title) }
        } else if workout.asksRepsInReserve, workout.repsInReserveAnswer == nil {
            answers = RepsInReserveAnswer.allCases.map { button(.answerRepsInReserve($0.rawValue), $0.title) }
        } else {
            return nil
        }
        return Step(
            id: id("question"), picture: picture, caption: exerciseName, title: text(.repsLeftQuestion), detail: nil, short: setNumber,
            answers: answers)
    }

    // MARK: Words

    private var picture: Step.Picture { workout.current.map { .exercise($0.id) } ?? .walk }
    private var exerciseName: String { workout.current.map { text($0.exercise.name) } ?? "" }
    private var progress: String { text(.workoutProgress(exercise: workout.index + 1, total: workout.entries.count)) }
    /// The set to do now, numbered as in the app, so the first one is 1.
    private var setNumber: String {
        guard let total = workout.current?.working.count else { return "" }
        guard let set = workout.currentSet else { return text(.activitySetNumber(number: total, total: total)) }
        return text(set.isWarmUp ? .activityWarmUp : .activitySetNumber(number: set.id, total: total))
    }

    private var nextSet: String? {
        guard let set = workout.currentSet, let exercise = workout.current?.exercise else { return nil }
        return text(
            .activitySet(
                name: text(SetText.name(number: set.id, isWarmUp: set.isWarmUp)),
                target: SetText(exercise, locale: locale).line(count: set.count, weightKg: set.weightKg)))
    }

    private var nextExercise: String? {
        workout.nextIndex.map { text(.activityNext(exercise: text(workout.entries[$0].exercise.name))) }
    }

    private var pauseButton: Button {
        workout.pausedAt == nil ? button(.pause, .workoutPause) : button(.resume, .workoutContinue)
    }

    /// The same place in the workout always has the same name.
    private func id(_ kind: String) -> String {
        [kind, "\(workout.index)", workout.currentSet.map { "\($0.id)" } ?? "-"].joined(separator: ".")
    }

    private func button(_ command: WorkoutCommand, _ title: LocalizedStringResource) -> Button {
        Button(command: command, title: text(title))
    }

    private func text(_ resource: LocalizedStringResource) -> String { resource.string(in: locale) }
}
