import Foundation

/// Turns a planned day into the workout for today, with targets based on past results.
struct NextWorkoutBuilder: Sendable {
    let catalog: ExerciseCatalog
    let blocks: BlockRules
    let breaks: BreakRules
    let recovery: RecoveryRules
    let selector: ExerciseSelector
    let starting: any StartingWeightAdvising
    let progression: ProgressionRules
    let personal: PersonalAdvisor
    let scheme: SetScheme
    let firstSetCorrection: FirstSetCorrection
    private let order: ExerciseOrderRules
    private let numbers: TrainingRuleValues
    private let walks: WalkRules?

    init(
        rules: TrainingRules, predictor: any StrengthPredicting, blocks: BlockRules = BlockRules(), calendar: Calendar = .current,
        dayCounter: (any DayCounting)? = nil
    ) {
        catalog = rules.catalog
        selector = rules.selector
        starting = rules.starting
        order = rules.order
        numbers = rules.numbers
        walks = rules.walks
        self.blocks = blocks
        personal = PersonalAdvisor(predictor: predictor, log: StrengthLog(catalog: rules.catalog, calendar: calendar))
        breaks = BreakRules(numbers: rules.numbers, dayCounter: dayCounter ?? CalendarDays(calendar: calendar))
        recovery = RecoveryRules(catalog: rules.catalog, numbers: rules.numbers)
        progression = ProgressionRules(
            blocks: blocks, starting: starting, numbers: rules.numbers, scheme: rules.scheme, top: rules.progress?.topOfEquipment)
        scheme = rules.scheme
        firstSetCorrection = FirstSetCorrection(starting: rules.starting, scheme: rules.scheme)
    }

    /// How the next workout differs from the plan. Every reason that holds now is in it.
    func loadReduction(plan: TrainingPlan, history: [WorkoutLog], now: Date) -> LoadReduction? {
        let adjusted = plan.adjustments.filter { $0.isActive(history: history, now: now) }.map { $0.loadReduction(numbers) }
        let parts =
            [breaks.loadReduction(plan: plan, history: history, now: now), weekLoadReduction(plan: plan, history: history)].compactMap(
                \.self) + adjusted
        return LoadReduction.combined(parts)
    }

    /// The reasons that really change this workout, to tell the user.
    func reasons(for day: TrainingDay, plan: TrainingPlan, loadReduction: LoadReduction?) -> [LoadReduction.Reason] {
        guard let loadReduction else { return [] }
        var seen: Set<LoadReduction.Reason> = []
        return loadReduction.parts.filter { part in
            switch part.reason {
            case .shorter:
                let full = self.workout(
                    day, plan: plan, loadReduction: LoadReduction.combined(loadReduction.parts.filter { $0.reason != .shorter }))
                return part.maxMinutes.map { !full.fits(minutes: $0) } ?? false
            case .sore, .skipped, .lighter: return day.exercises.contains { isAffected($0.exerciseID, by: part) }
            default: return true
            }
        }.map(\.reason).filter { seen.insert($0).inserted }
    }

    /// Asked after a block, because weights with help and first weights depend on it.
    func isBodyWeightOld(plan: TrainingPlan, history: [WorkoutLog], now: Date) -> Bool {
        plan.daysSinceBodyWeight(history: history, now: now, dayCounter: breaks.dayCounter)
            .map { $0 >= PlanConstants.daysUntilBodyWeightIsOld } ?? false
    }

    func weekLoadReduction(plan: TrainingPlan, history: [WorkoutLog]) -> LoadReduction? {
        BlockProgress(plan: plan, workouts: history).currentWeek.flatMap { blocks.loadReduction(week: $0, plan: plan) }
    }

    /// The next workout as it would be today, and later ones as the week has them.
    func preview(_ workout: BlockProgress.PlannedWorkout, plan: TrainingPlan, history: [WorkoutLog], now: Date) -> TrainingDay {
        let loadReduction =
            workout.state == .next ? loadReduction(plan: plan, history: history, now: now) : weekLoadReduction(plan: plan, history: history)
        return self.workout(workout.day, plan: plan, loadReduction: loadReduction)
    }

    /// A workout of any week of the block, without a break or a complaint of today.
    func preview(_ workout: BlockProgress.PlannedWorkout, week: Int, plan: TrainingPlan) -> TrainingDay {
        self.workout(workout.day, plan: plan, loadReduction: blocks.loadReduction(week: week, plan: plan))
    }

    /// A workout is never short of sets. It gets lighter, or it has fewer exercises.
    func workout(_ day: TrainingDay, plan: TrainingPlan, loadReduction: LoadReduction?) -> TrainingDay {
        guard let loadReduction else { return walking(day, plan.profile) }
        let base = walking(loadReduction.isFullBody && day.focus != .fullBody ? fullBody(day.id, from: plan.schedule) : day, plan.profile)
        let start = base.with(base.exercises.map { workout($0, loadReduction: loadReduction) })
        return loadReduction.partsInOrder.reduce(start) { workout, part in
            if let minutes = part.maxMinutes { return shortened(workout, to: minutes) }
            let items = workout.exercises.filter { part.reason != .skipped || $0.exerciseID != part.exercise }
            return items.isEmpty ? workout : workout.with(items)
        }
    }

    private func walking(_ day: TrainingDay, _ profile: UserProfile) -> TrainingDay {
        var day = day
        day.walks = walks?.usual(for: profile)
        return day
    }

    /// First the walks get shorter. Then the workout gets as many exercises as the time allows, with less rest where it is short.
    /// If that is still too long, more exercises go. Every exercise keeps its warm-up and all its sets.
    private func shortened(_ day: TrainingDay, to minutes: Int) -> TrainingDay {
        var day = day
        for shorter in day.walks.flatMap({ walks?.shorter(than: $0) }) ?? [] where !day.fits(minutes: minutes) { day.walks = shorter }
        guard !day.fits(minutes: minutes) else { return day }
        var items = day.exercises
        func fits() -> Bool { day.with(items).fits(minutes: minutes) }
        let limit = scheme.timeLimits.last { $0.minutes <= minutes } ?? scheme.timeLimits.first
        while let limit, items.count > max(limit.exercises, 1) { items.remove(at: leastNeeded(in: items, day: day.id)) }
        if limit?.isShort != false {
            for index in items.indices { items[index].restSeconds = numbers.leastRest(from: items[index].restSeconds) }
        }
        while !fits(), items.count > 1 { items.remove(at: leastNeeded(in: items, day: day.id)) }
        return day.with(items)
    }

    /// The last one that is not the only leg, push or pull exercise. If each is the only one, the legs stay, and the push and the pull take turns from day to day.
    private func leastNeeded(in items: [PlannedExercise], day: TrainingDay.ID) -> Int {
        let parts = items.map { catalog[$0.exerciseID]?.movementGroup }
        let kept: MovementGroup = day.isMultiple(of: 2) ? .push : .pull
        return parts.indices.last { index in parts[index] == nil || parts.count { $0 == parts[index] } > 1 }
            ?? parts.lastIndex { $0 != .legs && $0 != kept } ?? parts.lastIndex { $0 != .legs } ?? parts.count - 1
    }

    private func isAffected(_ id: Exercise.ID, by loadReduction: LoadReduction) -> Bool {
        if let exercise = loadReduction.exercise { return exercise == id }
        guard let area = loadReduction.area else { return true }
        return catalog[id].map { area.muscles.contains($0.muscle) } ?? false
    }

    func trains(_ area: BodyArea, on day: TrainingDay) -> Bool {
        day.exercises.contains { catalog[$0.exerciseID].map { area.muscles.contains($0.muscle) } ?? false }
    }

    func workout(_ item: PlannedExercise, loadReduction: LoadReduction?) -> PlannedExercise {
        let parts = loadReduction?.parts.filter { isAffected(item.exerciseID, by: $0) } ?? []
        var item = item
        if parts.contains(where: \.isReturn) { item.repsInReserve = max(item.repsInReserve, numbers.repsInReserveAfterBreak) }
        return item
    }

    /// One known exercise for each main muscle.
    private func fullBody(_ id: TrainingDay.ID, from schedule: WeekSchedule) -> TrainingDay {
        let all = schedule.days.flatMap(\.exercises)
        let items = MuscleGroup.main.compactMap { muscle in all.first { catalog[$0.exerciseID]?.muscle == muscle } }
        return TrainingDay(id: id, focus: .fullBody, exercises: order.sorted(items))
    }

    /// True when the day uses lighter equipment because an empty bar is too much for a first workout.
    func leavesOutBar(on day: TrainingDay, plan: TrainingPlan) -> Bool {
        day.exercises.contains { item in
            guard let exercise = catalog[item.exerciseID], exercise.load != .barbell else { return false }
            return selector.leavesOutBar(for: exercise.muscle, profile: plan.profile, confirmed: plan.confirmedBars)
        }
    }

    /// - Parameter history: every finished workout, newest first.
    /// - Parameter week: of the block. Nil for the one the user is in.
    func weightSuggestion(
        for item: PlannedExercise, exercise: Exercise, machine number: Int? = nil, week: Int? = nil, plan: TrainingPlan,
        history: [WorkoutLog],
        loadReduction: LoadReduction?, now: Date
    ) -> WeightSuggestion {
        let machine = plan.machine(for: exercise.id)
        let number = number ?? machine.current
        let absence = absence(of: exercise.id, plan: plan, history: history, now: now)
        let usable = absence?.isRestart == true ? [] : breaks.usable(history, plan: plan, now: now)
        let week = week ?? BlockProgress(plan: plan, workouts: history).currentWeek ?? PlanConstants.weeksInTrainingBlock
        let isTooEarly = plan.profile.experience == .beginner && plan.stage == 1 && week < scheme.progression.firstRisingWeekOfBeginners
        let situation = ProgressionRules.Situation(
            item: item, exercise: exercise.adapted(to: plan.profile.limitations), profile: plan.profile, history: usable,
            machine: number, stepKg: machine.step(of: number), heaviestKg: machine.heaviest(of: number),
            lighterStart: plan.blockAnswers.lighterStarts[exercise.id], isTooEarlyToRise: isTooEarly)
        let limit =
            lastWeight(of: exercise.id, machine: number, in: usable) == nil
            ? lastWeight(of: exercise.id, machine: number, in: history) : nil
        func next(_ part: LoadReduction?) -> WeightSuggestion {
            let next = progression.weightSuggestion(for: situation, loadReduction: part)
            return limit.map { next.noHarder(than: $0, isHelp: situation.isHelp) } ?? next
        }
        let usual = next(nil)
        let parts =
            (loadReduction?.parts.filter { isAffected(exercise.id, by: $0) && $0.changesTargets } ?? []) + [absence].compactMap(\.self)
        let harder = parts.first { $0.reason == .heavier }.map(next)
        var target = harder ?? usual.easiest(with: parts.map(next), isHelp: situation.isHelp)
        // Easy already, and still too hard: the weight does not go down twice, the repetitions do.
        let others = parts.filter { $0.asksForLess && $0.reason != .lighter }
        if others.count < parts.count, parts.contains(where: { $0.reason == .lighter }), !others.isEmpty {
            let easy = usual.easiest(with: others.map(next), isHelp: situation.isHelp)
            if (target.weightKg, target.count, target.extraReps) == (easy.weightKg, easy.count, easy.extraReps) {
                target = progression.withFewerReps(target, isTimed: exercise.isTimed)
            }
        }
        if parts.contains(where: \.asksForLess) {
            // Without a lighter weight there are fewer repetitions, so the easier sets with more of them do not fit.
            let isLighter = target.weightKg != usual.weightKg
            target.mode = isLighter && parts.contains { $0.isEasierWorkout == true } ? .easier : .hold
        } else {
            target.mode = harder?.mode ?? usual.mode
        }
        target.weightKg = target.weightKg.map(situation.steps.marked)
        target.sets = sets(of: situation, target)
        // The sets have the last word on the repetitions.
        let deciding = target.sets.first { target.mode == .easier ? $0.kind == .working : $0.role == .middle }
        if let deciding { target.count = deciding.count }
        return target
    }

    /// Nil unless a whole block went by without the exercise.
    private func absence(of id: Exercise.ID, plan: TrainingPlan, history: [WorkoutLog], now: Date) -> LoadReduction? {
        guard let index = history.firstIndex(where: { $0.exercises.contains { $0.exerciseID == id } }) else { return nil }
        let last = history[index]
        guard history[..<index].contains(where: { $0.position.block != last.position.block && $0.position.block != plan.block }) else {
            return nil
        }
        let days = breaks.dayCounter.days(from: last.finishedAt, to: now)
        return breaks.loadReduction(for: id, daysWithout: days, age: plan.profile.age)
    }

    private func sets(of situation: ProgressionRules.Situation, _ target: WeightSuggestion) -> [PlannedSet] {
        guard let weight = target.weightKg else {
            return scheme.sets(target: target.count, isTimed: situation.exercise.isTimed, count: situation.item.sets)
        }
        return scheme.sets(
            of: situation.exercise.id, weightKg: weight, mode: target.mode, count: situation.item.sets, extraReps: target.extraReps,
            person: situation.person, steps: situation.steps)
    }

    /// The weight of the deciding set.
    func lastWeight(of id: Exercise.ID, machine: Int, in history: [WorkoutLog]) -> Double? {
        history.lazy.compactMap { ExerciseResult(of: id, machine: machine, in: $0)?.weightKg }.first
    }

    func weightSuggestions(
        for workout: TrainingDay, plan: TrainingPlan, history: [WorkoutLog], loadReduction: LoadReduction?, week: Int? = nil,
        now: Date
    ) -> [Exercise.ID: WeightSuggestion] {
        let pairs = workout.exercises.compactMap { item in
            catalog[item.exerciseID].map {
                (
                    $0.id,
                    weightSuggestion(
                        for: item, exercise: $0, week: week, plan: plan, history: history, loadReduction: loadReduction, now: now)
                )
            }
        }
        return Dictionary(pairs) { first, _ in first }
    }

    /// What the small model says about the weights the rules want, for every exercise of the plan.
    func predictions(plan: TrainingPlan, history: [WorkoutLog], now: Date) -> PersonalPredictions {
        let loadReduction = loadReduction(plan: plan, history: history, now: now)
        var seen: Set<Exercise.ID> = []
        let questions = plan.schedule.days.flatMap(\.exercises).compactMap { item -> PersonalAdvisor.Question? in
            guard seen.insert(item.exerciseID).inserted, let exercise = catalog[item.exerciseID] else { return nil }
            let weightSuggestion = weightSuggestion(
                for: workout(item, loadReduction: loadReduction), exercise: exercise, plan: plan, history: history,
                loadReduction: loadReduction, now: now)
            return PersonalAdvisor.Question(
                exercise: exercise, machine: plan.machine(for: item.exerciseID).current, weightSuggestion: weightSuggestion,
                bodyWeightKg: Double(plan.profile.weightKg))
        }
        return personal.predictions(questions, history: history, isEasy: loadReduction?.isEasy ?? false, now: now)
    }

    /// One exercise of a workout with its targets.
    /// - Parameter sets: fewer working sets than planned, when some were done with another exercise.
    func entry(
        for item: PlannedExercise, exercise: Exercise, sets: Int? = nil, plan: TrainingPlan, history: [WorkoutLog],
        loadReduction: LoadReduction?,
        personal: PersonalPredictions, now: Date
    ) -> WorkoutDraft.Entry {
        let machine = plan.machine(for: exercise.id).current
        var item = item
        if let sets { item.sets = max(sets, 1) }
        let target = weightSuggestion(for: item, exercise: exercise, plan: plan, history: history, loadReduction: loadReduction, now: now)
        var entry = WorkoutDraft.Entry(planned: item, target: target, machine: machine, load: exercise.load)
        entry.prediction = personal[exercise.id, machine]
        return entry
    }

    func draft(
        for day: TrainingDay, position: WorkoutPosition, plan: TrainingPlan, history: [WorkoutLog], personal: PersonalPredictions, now: Date
    ) -> WorkoutDraft {
        let loadReduction = loadReduction(plan: plan, history: history, now: now)
        let workout = workout(day, plan: plan, loadReduction: loadReduction)
        let entries = workout.exercises.compactMap { item in
            catalog[item.exerciseID].map {
                entry(for: item, exercise: $0, plan: plan, history: history, loadReduction: loadReduction, personal: personal, now: now)
            }
        }
        return WorkoutDraft(
            position: position, startedAt: now, entries: entries, loadReduction: loadReduction,
            tip: Tip.allCases.first { !plan.seenTips.contains($0) },
            planned: day.exercises.map(\.exerciseID), bodyWeightKg: Double(plan.profile.weightKg), walks: WalkState.all(of: workout))
    }
}
