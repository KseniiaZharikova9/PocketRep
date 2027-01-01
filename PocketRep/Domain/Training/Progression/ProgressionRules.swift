import Foundation

/// Plain rules that turn past results into the next target. No language model takes part.
struct ProgressionRules: Sendable {
    /// Choices of this app.
    private enum Step {
        static let repsAfterGoodWorkout = 1
        /// Asked for by the user, where the next weight is too big a jump.
        static let repsWhenUserAsks = 2
        static let secondsWhenUserAsks = 10
        static let secondsAfterGoodWorkout = 5
        static let mostRepsWithoutWeight = 30
        /// Older versions planned two sets. One says too little.
        static let fewestSetsToJudgeProgress = 2
        static let longestHoldInSeconds = 60
    }

    let blocks: BlockRules
    let starting: any StartingWeightAdvising
    let numbers: TrainingRuleValues
    let scheme: SetScheme
    let top: ProgressRules.TopOfEquipment?

    /// Everything about the exercise that the rules look at.
    struct Situation {
        let item: PlannedExercise
        let exercise: Exercise
        let profile: UserProfile
        /// Finished workouts, newest first.
        let history: [WorkoutLog]
        var machine = 1
        /// Of the user's own machine, if it is known.
        var stepKg: Double?
        var heaviestKg: Double?
        /// Accepted at the start of the block. It counts until a workout with it is done.
        var lighterStart: BlockAnswers.LighterStart?
        /// A beginner in the first weeks.
        var isTooEarlyToRise = false

        var steps: WeightSteps {
            WeightSteps(exercise, step: stepKg, heaviest: heaviestKg, bodyWeightKg: profile.weightKg, unit: profile.weightUnit)
        }
        var isHelp: Bool { exercise.load == .assistance }
        var person: SetScheme.Person { .init(age: profile.age, goal: profile.goal) }
        /// Newest first, back to the first one with another weight. No rule looks further, and a log of years is long.
        func latestResults(where isIncluded: (WorkoutLog) -> Bool) -> [ExerciseResult] {
            var results: [ExerciseResult] = []
            for workout in history where isIncluded(workout) {
                guard let result = ExerciseResult(of: exercise.id, machine: machine, in: workout) else { continue }
                results.append(result)
                if result.weightKg != results.first?.weightKg { break }
            }
            return results
        }
    }

    /// - Parameters:
    ///   - loadReduction: set when this workout is meant to be easier or no harder than the last.
    func weightSuggestion(for now: Situation, loadReduction: LoadReduction? = nil) -> WeightSuggestion {
        guard now.exercise.usesWeight else { return withoutWeight(now, loadReduction) }
        // An easier workout says nothing about progress.
        let building = now.latestResults { !blocks.isEasy($0) }
        let usual = scheme.usualReps(of: now.exercise.id, for: now.person)
        // Done, but the weight was never entered: like the first time.
        guard let latest = building.first ?? now.latestResults { _ in true }.first, let weight = latest.weightKg else {
            let start = first(now, usual)
            return loadReduction.map { eased(start, now, $0) } ?? start
        }
        if let start = now.lighterStart, start.machine == now.machine, isWaiting(start, now) {
            let target = WeightSuggestion(count: usual, weightKg: start.weightKg, reason: .lighterStart)
            return loadReduction.map { eased(target, now, $0, last: latest) } ?? target
        }
        let steps = now.steps
        let added = latest.planned.map { max($0 - usual, 0) } ?? 0
        func target(_ weight: Double, _ reason: WeightSuggestion.Reason, added: Int = 0) -> WeightSuggestion {
            WeightSuggestion(
                count: usual + added, weightKg: weight, reason: reason, mode: mode(now, building, weightKg: weight), extraReps: added)
        }
        func keep(_ reason: WeightSuggestion.Reason) -> WeightSuggestion { target(weight, reason, added: added) }

        if let loadReduction { return eased(keep(.afterBreak), now, loadReduction, last: latest) }
        let misses = building.prefix { $0.weightKg == weight && $0.missed >= scheme.progression.missedReps }.count
        if misses >= scheme.progression.missedWorkouts, steps.canGetEasier(from: weight) {
            return target(steps.easier(weight), now.isHelp ? .moreHelp : .lowerWeight)
        }
        if !latest.isReached { return keep(.tryAgain) }
        if latest.effort == .hard { return keep(.feltHard) }
        if !latest.reachedLast { return keep(.tryAgain) }

        let canRise = steps.canGetHarder(from: weight), most = mostReps(now, weight)
        let ready = scheme.readyReps(usual: usual, stepShare: steps.share(from: weight, to: steps.harder(weight)))
        func wentWell(_ result: ExerciseResult) -> Bool {
            result.isReached && result.reachedLast && result.effort != .hard
                && (result.repsInReserveAnswer == nil || result.left(above: usual) >= scheme.progression.fewestRepsInReserve)
        }
        func isReady(_ result: ExerciseResult) -> Bool { result.count >= ready - (result.saidLeft ?? 0) || result.count >= most }

        guard wentWell(latest) else { return keep(.onceMore) }
        if canRise {
            let readyWorkouts = building.prefix { $0.weightKg == weight && wentWell($0) && isReady($0) }
            if scheme.progression.areEnough(Array(readyWorkouts)) {
                return target(steps.harder(weight), now.isHelp ? .lessHelp : .addWeight)
            }
            if isReady(latest) { return keep(.onceMore) }
        }
        // First more repetitions, one workout after the other, then the weight.
        guard usual + added < most else { return keep(.atTheTop) }
        return target(weight, .addReps, added: min(added + scheme.progression.addedReps, most - usual))
    }

    private func isWaiting(_ start: BlockAnswers.LighterStart, _ now: Situation) -> Bool {
        !now.history.lazy.prefix { $0.finishedAt > start.date }.contains {
            !blocks.isEasy($0) && ExerciseResult(of: now.exercise.id, machine: now.machine, in: $0) != nil
        }
    }

    /// Where no heavier weight is left, only repetitions can go on.
    private func mostReps(_ now: Situation, _ weight: Double) -> Int {
        let usual = scheme.mostReps(of: now.exercise.id)
        guard now.steps.isAtTheEnd(weight), let top else { return usual }
        return max(scheme.isSmall(now.exercise.id) ? top.mostRepsOfSmallMuscles : top.mostReps, usual)
    }

    /// Too much at once. Where dumbbells start to come in larger steps, the first one is too.
    private func isBigJump(from weight: Double, _ steps: WeightSteps) -> Bool {
        !scheme.isWithinLimit(steps.share(from: weight, to: steps.harder(weight))) || steps.getsCoarser(after: weight)
    }

    // MARK: Hold or rising

    /// The last set gets heavier once the exercise is known and went well at this weight.
    private func mode(_ now: Situation, _ building: [ExerciseResult], weightKg: Double) -> SetMode {
        guard !now.isTooEarlyToRise, now.exercise.avoidFor.isDisjoint(with: now.profile.limitations) else { return .hold }
        let rule = scheme.heavierLastSet(of: now.exercise.id, after: weightKg, person: now.person, steps: now.steps)
        return rule?.isEarned(by: building, nextWeightKg: weightKg) == true ? .rising : .hold
    }

    // MARK: Easier or harder on purpose

    /// - Parameter last: nil the first time.
    private func eased(_ target: WeightSuggestion, _ now: Situation, _ loadReduction: LoadReduction, last: ExerciseResult? = nil)
        -> WeightSuggestion
    {
        guard let weight = target.weightKg else { return target }
        let steps = now.steps
        switch loadReduction.reason {
        case .weekOff, .forgotToLog, .shorter, .skipped:
            return target
        case .halfYearOff where loadReduction.isEasierWorkout != true:
            return target
        case .lighterWeek, .twoWeeksOff, .fourWeeksOff, .eightWeeksOff, .halfYearOff, .mildCold, .afterIllness, .tired, .sore:
            let reason: WeightSuggestion.Reason =
                loadReduction.reason == .lighterWeek ? .lighterWeek : loadReduction.isReturn ? .easyReturn : .easierToday
            // Whichever is lighter counts, never both reductions together.
            let shared = share(of: weight, loadReduction, steps)
            let lighter = loadReduction.isEasierWorkout == true ? scheme.lighter(weight, steps) : weight
            let next = now.isHelp ? max(lighter, shared) : min(lighter, shared)
            // Nothing lighter to take: fewer repetitions instead.
            guard next != weight else { return fewerReps(than: target, now, reason) }
            return WeightSuggestion(
                count: usual(now), weightKg: next, reason: reason, mode: loadReduction.isEasierWorkout == true ? .easier : .hold)
        case .heavier:
            // One step at most, and only after a workout that went well.
            guard let last, last.effort != .hard, last.isReached else { return target }
            if steps.canGetHarder(from: weight), !isBigJump(from: weight, steps) {
                return WeightSuggestion(count: usual(now), weightKg: steps.harder(weight), reason: now.isHelp ? .lessHelp : .addWeight)
            }
            let most = mostReps(now, weight) - usual(now), added = min(target.extraReps + Step.repsWhenUserAsks, most)
            guard added > target.extraReps else { return target.with(weightKg: weight, reason: .atTheTop) }
            return WeightSuggestion(count: usual(now) + added, weightKg: weight, reason: .addReps, mode: target.mode, extraReps: added)
        case .lighter:
            // One step down. The next workouts go on from there.
            let next = steps.easier(weight)
            let isPossible =
                now.isHelp
                || (steps.canGetEasier(from: weight)
                    && weight - next <= weight * scheme.steps.largestDown + WorkoutConstants.roundingToleranceForWeightsInKg)
            guard isPossible else { return fewerReps(than: target, now, .easierToday) }
            return WeightSuggestion(count: usual(now), weightKg: next, reason: now.isHelp ? .moreHelp : .easierToday)
        }
    }

    /// The same weight with fewer repetitions in every set, and no heavier last one.
    private func fewerReps(than target: WeightSuggestion, _ now: Situation, _ reason: WeightSuggestion.Reason) -> WeightSuggestion {
        let fewer = min(target.extraReps, 0) - Step.repsWhenUserAsks
        return WeightSuggestion(count: usual(now) + fewer, weightKg: target.weightKg, reason: reason, extraReps: fewer)
    }

    /// The same target with fewer repetitions or seconds in every set.
    func withFewerReps(_ target: WeightSuggestion, isTimed: Bool) -> WeightSuggestion {
        let fewer = isTimed ? Step.secondsWhenUserAsks : Step.repsWhenUserAsks
        return WeightSuggestion(
            count: max(target.count - fewer, 1), weightKg: target.weightKg, reason: .easierToday, mode: target.mode,
            extraReps: target.extraReps - fewer)
    }

    private func usual(_ now: Situation) -> Int { scheme.usualReps(of: now.exercise.id, for: now.person) }

    /// The share a rule asks for, on the steps of the equipment. Where that is too big a jump, the weight stays.
    private func share(of weight: Double, _ loadReduction: LoadReduction, _ steps: WeightSteps) -> Double {
        let eased =
            loadReduction.reason == .afterIllness
            ? steps.easedToNearest(weight, share: loadReduction.loadShare) : steps.eased(weight, share: loadReduction.loadShare)
        let most = max(scheme.steps.largestDown, 1 - loadReduction.loadShare)
        return steps.isHelp || weight - eased <= weight * most + WorkoutConstants.roundingToleranceForWeightsInKg ? eased : weight
    }

    /// The number from the table. The question after the first set corrects it.
    private func first(_ now: Situation, _ usual: Int) -> WeightSuggestion {
        if let confirmed = now.item.confirmedLoadKg { return WeightSuggestion(count: usual, weightKg: confirmed, reason: .emptyBar) }
        return WeightSuggestion(
            count: usual, weightKg: starting.firstWeight(for: now.exercise, profile: now.profile, stepKg: now.stepKg), reason: .firstTime)
    }

    // MARK: Without a weight

    /// The same target in every set. It grows by repetitions or seconds.
    private func withoutWeight(_ now: Situation, _ loadReduction: LoadReduction?) -> WeightSuggestion {
        let item = now.item, isTimed = now.exercise.isTimed
        let all = now.history.compactMap { workout in
            workout.exercises.first { $0.exerciseID == now.exercise.id && !$0.sets.isEmpty }.map { (workout, $0.sets) }
        }
        let start = item.target.lowerBound
        guard let (workout, sets) = all.first(where: { !blocks.isEasy($0.0) }) ?? all.first else {
            let isEasier = loadReduction?.isEasierWorkout == true || loadReduction?.reason == .lighter
            return WeightSuggestion(
                count: isEasier ? easierCount(than: start, start: start, isTimed) : start, weightKg: nil, reason: .firstTime)
        }
        let lowest = sets.map(\.count).min() ?? start
        let most = max(isTimed ? Step.longestHoldInSeconds : Step.mostRepsWithoutWeight, item.target.upperBound)
        func keep(_ reason: WeightSuggestion.Reason) -> WeightSuggestion {
            WeightSuggestion(count: min(max(lowest, start), most), weightKg: nil, reason: reason)
        }
        func easier(_ reason: WeightSuggestion.Reason) -> WeightSuggestion {
            WeightSuggestion(count: easierCount(than: max(lowest, start), start: start, isTimed), weightKg: nil, reason: reason)
        }
        switch loadReduction?.reason {
        case .lighterWeek: return easier(.lighterWeek)
        case .weekOff, .forgotToLog: return keep(.afterBreak)
        case .twoWeeksOff, .fourWeeksOff, .eightWeeksOff: return easier(.easyReturn)
        case .afterIllness, .mildCold, .sore, .tired: return easier(.easierToday)
        case .heavier:
            // Not beyond what the plan asks for. At the top a harder exercise is the next step.
            if workout.effort != .hard, lowest >= start, lowest < item.target.upperBound {
                return WeightSuggestion(
                    count: min(lowest + (isTimed ? Step.secondsWhenUserAsks : Step.repsWhenUserAsks), item.target.upperBound),
                    weightKg: nil, reason: .addReps)
            }
        case .lighter:
            return WeightSuggestion(
                count: max(max(lowest, start) - (isTimed ? Step.secondsWhenUserAsks : Step.repsWhenUserAsks), 1), weightKg: nil,
                reason: .easierToday)
        case .halfYearOff, .shorter, .skipped, nil: break
        }
        if lowest < start { return keep(.tryAgain) }
        if workout.effort == .hard { return keep(.feltHard) }
        if sets.count < Step.fewestSetsToJudgeProgress { return keep(.tryAgain) }
        return lowest >= most
            ? keep(.atTheTop)
            : WeightSuggestion(
                count: min(lowest + (isTimed ? Step.secondsAfterGoodWorkout : Step.repsAfterGoodWorkout), most), weightKg: nil,
                reason: .addReps)
    }

    /// The start of the planned range, or a step below where that is already the target.
    private func easierCount(than count: Int, start: Int, _ isTimed: Bool) -> Int {
        max(min(start, count - (isTimed ? Step.secondsWhenUserAsks : Step.repsWhenUserAsks)), 1)
    }
}
