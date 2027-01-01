import Foundation

struct TrainingPlanEditor: TrainingPlanEditing {
    private let rules: TrainingRules
    private let prescriber: SetsAndRepsRules
    private let planBuilder: TrainingPlanBuilder
    private let validator: PlanValidator
    private let balance: WeeklyVolumeRules
    private let ranking: (any ExerciseRanking)?

    /// - Parameter ranking: orders the choices of a swap. Plans do not use it.
    init(rules: TrainingRules, ranking: (any ExerciseRanking)? = nil) {
        self.rules = rules
        self.ranking = ranking
        prescriber = SetsAndRepsRules(rules: rules)
        planBuilder = TrainingPlanBuilder(rules: rules)
        validator = PlanValidator(rules: rules)
        balance = WeeklyVolumeRules(rules: rules)
    }

    func updated(_ plan: TrainingPlan, keeping done: Set<Exercise.ID>) -> TrainingPlan {
        var plan = withCurrentSets(movedToTheGym(plan))
        for day in plan.schedule.days {
            for item in day.exercises where !done.contains(item.exerciseID) && !plan.confirmedBars.contains(item.exerciseID) {
                guard let heavy = rules.catalog[item.exerciseID], rules.selector.isBarTooHeavy(heavy, for: plan.profile) else { continue }
                let taken = Set(plan.schedule.days.first { $0.id == day.id }?.exercises.map(\.exerciseID) ?? [])
                let lighter = rules.selector.candidates(for: heavy.muscle, profile: plan.profile, confirmed: plan.confirmedBars)
                    .first { !taken.contains($0.id) }
                if let lighter { plan = replacing(heavy.id, with: lighter.id, onDay: day.id, in: plan) }
            }
        }
        return plan
    }

    func canRun(_ plan: TrainingPlan, history: [WorkoutLog]) -> Bool {
        let areSuitable = plan.schedule.days.flatMap(\.exercises).allSatisfy { item in
            guard let exercise = rules.catalog[item.exerciseID] else { return false }
            return rules.selector.suits(exercise, plan.profile)
                || (plan.confirmed.contains(exercise.id)
                    && rules.selector.isAllowed(exercise, for: plan.profile, confirmed: plan.confirmed))
        }
        // New rules for the sets change no exercise, so such a plan can still be brought back.
        let current = withCurrentSets(plan)
        return areSuitable && updated(current, keeping: Set(history.flatMap(\.exercises).map(\.exerciseID))) == current
    }

    /// The same exercises with the sets of today's rules. The week stays inside its limits.
    private func withCurrentSets(_ plan: TrainingPlan) -> TrainingPlan {
        guard plan.setRules != PlanConstants.currentVersionOfSetRules else { return plan }
        var next = plan
        next.setRules = PlanConstants.currentVersionOfSetRules
        next.schedule = balance.withCurrentSets(plan.schedule, profile: plan.profile, wishes: plan.wishes)
        if let muscle = next.wishes.emphasis {
            next.schedule = balance.emphasizing(
                muscle, in: next.schedule, profile: next.profile, wishes: next.wishes, confirmed: next.confirmed, stage: next.stage)
        }
        // An undo must not bring the old sets back.
        if let before = next.changes.first?.before {
            let schedule = balance.withCurrentSets(before.schedule, profile: before.profile, wishes: before.wishes)
            next.changes[0].before = PlanState(
                profile: before.profile, schedule: schedule, block: before.block, wishes: before.wishes, adjustments: before.adjustments,
                blockAnswers: before.blockAnswers, emptyBarAnswers: before.emptyBarAnswers)
        }
        return next
    }

    /// Plans with exercises that were retired are made again for a gym. The new block keeps old results apart.
    private func movedToTheGym(_ plan: TrainingPlan) -> TrainingPlan {
        let archived = rules.catalog.archivedIDs
        guard plan.schedule.days.flatMap(\.exercises).contains(where: { archived.contains($0.exerciseID) }),
            let schedule = try? planBuilder.makeSchedule(for: plan.profile, stage: plan.stage)
        else { return plan }
        var next = plan
        (next.schedule, next.block, next.notice) = (schedule, plan.block + 1, .gymPlan)
        for bar in rules.catalog.exercises where plan.confirmedBars.contains(bar.id) { next = adding(bar, to: next) }
        return next
    }

    func startingNextBlock(_ plan: TrainingPlan) -> TrainingPlan {
        var next = plan
        next.block += 1
        next.stage += 1
        return prescribedAnew(next)
    }

    /// The same exercises for the person as they are now.
    private func prescribedAnew(_ plan: TrainingPlan) -> TrainingPlan {
        var next = plan
        next.schedule = WeekSchedule(
            days: plan.schedule.days.map { day in
                day.with(
                    rules.order.sorted(
                        day.exercises.map { old in
                            guard let exercise = rules.catalog[old.exerciseID] else { return old }
                            var item = prescribed(exercise, in: next)
                            item.confirmedLoadKg = old.confirmedLoadKg
                            return item
                        }, first: plan.wishes.emphasis))
            })
        if let muscle = next.wishes.emphasis {
            next.schedule = balance.emphasizing(
                muscle, in: next.schedule, profile: next.profile, wishes: next.wishes, confirmed: next.confirmed, stage: next.stage)
        }
        return next
    }

    func startingNextBlock(_ plan: TrainingPlan, with answer: NewBlockAnswer, history: [WorkoutLog], on date: Date) -> TrainingPlan {
        var base = plan
        base.profile.growOlder(on: date, countedFrom: history.last?.finishedAt ?? date)
        if let weight = answer.bodyWeightKg { base.profile.setWeight(weight, on: date) }
        var next = startingNextBlock(fitting(base, history: history))
        for offer in answer.offer?.exercises ?? [] { next.blockAnswers.note(.declined, for: offer.exercise, stage: next.stage) }
        if case .level = answer.offer { next.blockAnswers.declineLevel(stage: next.stage) }
        if answer.offer != nil { next.blockAnswers.lastAskedInStage = next.stage }
        let changes = answer.changes
        guard !changes.isEmpty, var changed = changing(changes, in: next, history: history, on: date) else { return next }
        // Nothing is done in the new block yet, so a new plan does not need another one.
        changed.block = next.block
        for change in changes {
            switch change {
            case .lighterStart(let id, _): changed.blockAnswers.note(.lighter, for: id, stage: next.stage)
            case .replace(_, let new): changed.blockAnswers.note(.swap, for: new, stage: next.stage)
            default: break
            }
        }
        return changed
    }

    /// A person who weighs less or gets older can be too light for an empty bar by the table. Bars that were lifted stay.
    private func fitting(_ plan: TrainingPlan, history: [WorkoutLog]) -> TrainingPlan {
        var plan = plan
        let done = Set(history.flatMap(\.exercises).map(\.exerciseID))
        for id in Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID)).intersection(done) {
            guard let bar = rules.catalog[id], rules.selector.isBarTooHeavy(bar, for: plan.profile) else { continue }
            plan.emptyBarAnswers[id] = .yes
        }
        return updated(plan, keeping: done)
    }

    func changing(_ changes: [PlanChange], in plan: TrainingPlan, history: [WorkoutLog], on date: Date) -> TrainingPlan? {
        var plan = plan
        plan.adjustments.removeAll { !$0.isActive(history: history, now: date) }
        var next = plan
        var needsPlan = false
        var avoided: Set<Exercise.ID> = []
        var known = Set(next.schedule.days.flatMap(\.exercises).map(\.exerciseID))
        for change in changes {
            switch change {
            case .goal(let goal): next.profile.goal = goal
            case .experience(let experience):
                next.profile.experience = experience
                next.blockAnswers.beginLevel(on: date)
            case .days(let days): next.profile.daysPerWeek = days
            case .split(let split): next.profile.preferredSplit = split
            case .protected(let areas): next.profile.limitations = areas
            case .hurts(let area):
                next.profile.limitations.insert(area)
                next.wishes.careful = next.wishes.careful?.filter { rules.catalog[$0]?.avoidFor.contains(area) == false }
                guard
                    let schedule = balance.protecting(
                        area, in: next.schedule, profile: next.profile, wishes: next.wishes, confirmed: next.confirmed)
                else { return nil }
                next.schedule = schedule
                continue
            case .leaveOut(let id):
                next.wishes.leftOut.insert(id)
                next.wishes.included.removeAll { $0 == id }
            case .include(let id):
                next.wishes.leftOut.remove(id)
                if !next.wishes.included.contains(id) { next.wishes.included.append(id) }
            case .emphasize(let muscle):
                if let old = next.wishes.emphasis {
                    next.schedule = balance.withoutEmphasis(on: old, in: next.schedule, profile: next.profile)
                }
                next.wishes.emphasis = muscle
                next.schedule = balance.emphasizing(
                    muscle, in: next.schedule, profile: next.profile, wishes: next.wishes, confirmed: next.confirmed, stage: next.stage)
                continue
            case .replace(let old, let new):
                if rules.catalog[new]?.isChoice(for: next.profile.limitations) == true {
                    next.wishes.careful = (next.wishes.careful ?? []).union([new])
                }
                if rules.catalog[new]?.needsConfirmation == true { next.emptyBarAnswers[new] = .yes }
                for day in next.schedule.days where day.exercises.contains(where: { $0.exerciseID == old }) {
                    next = replacing(old, with: new, onDay: day.id, in: next)
                }
                continue
            case .lighterStart(let id, let weight):
                next.blockAnswers.lighterStarts[id] = BlockAnswers.LighterStart(
                    weightKg: weight, machine: next.machine(for: id).current, date: date)
                continue
            case .birthYear: continue
            case .age(let years):
                let reserve = rules.effort.minimumReserve(for: next.profile)
                next.profile.setAge(years, on: date)
                next = fitting(next, history: history)
                if rules.effort.minimumReserve(for: next.profile) != reserve { next = prescribedAnew(next) }
                continue
            case .bodyWeight(let weight):
                next.profile.setWeight(weight, on: date)
                next = fitting(next, history: history)
                continue
            case .adjust(let kind):
                guard !next.adjustments.contains(where: { $0.kind == kind }) else { continue }
                next.adjustments.removeAll { $0.isReplaced(by: kind) }
                next.adjustments.append(NextWorkoutAdjustment(kind: kind, created: date))
                continue
            case .newPlan:
                next.wishes.included = []
                known = []
                avoided = Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID))
            }
            needsPlan = true
        }
        if needsPlan {
            guard
                let schedule = try? planBuilder.makeSchedule(
                    for: next.profile, stage: next.stage, wishes: next.wishes, known: known, avoided: avoided)
            else { return nil }
            next.schedule = schedule
            for bar in rules.catalog.exercises where next.confirmedBars.contains(bar.id) && !next.wishes.leftOut.contains(bar.id) {
                next = adding(bar, to: next)
            }
        }
        guard next.state != plan.state, validator.issues(in: next.schedule, for: next.profile, confirmed: next.confirmed).isEmpty else {
            return nil
        }
        if changes.contains(where: \.startsNewBlock) { next.block += 1 }
        next.changes =
            [PlanChangeEntry(id: UUID(), date: date, changes: changes, before: plan.state)]
            + plan.changes.prefix(PlanConstants.numberOfPlanChangesToKeep - 1).map {
                PlanChangeEntry(id: $0.id, date: $0.date, changes: $0.changes)
            }
        return next
    }

    func isStarting(_ plan: TrainingPlan) -> Bool { prescriber.isStarting(plan.profile, stage: plan.stage) }

    func undoing(in plan: TrainingPlan) -> TrainingPlan {
        guard let last = plan.changes.first, let before = last.before else { return plan }
        var next = plan
        (next.profile, next.schedule, next.block, next.wishes, next.adjustments) = (
            before.profile, before.schedule, before.block, before.wishes, before.adjustments
        )
        if let answers = before.blockAnswers { next.blockAnswers = answers }
        if let answers = before.emptyBarAnswers { next.emptyBarAnswers = answers }
        // The gym did not change back.
        next.profile.gymUnit = plan.profile.gymUnit
        next.changes.removeFirst()
        return next
    }

    func extras(for plan: TrainingPlan) -> [Exercise] {
        MuscleGroup.allCases.filter(\.isSmall).flatMap {
            rules.selector.candidates(for: $0, profile: plan.profile, confirmed: plan.confirmedBars)
        }
    }

    func prescribed(_ exercise: Exercise, in plan: TrainingPlan) -> PlannedExercise {
        prescriber.prescribe(exercise, profile: plan.profile)
    }

    func settingStep(_ step: Double, for id: Exercise.ID, in plan: TrainingPlan) -> TrainingPlan {
        guard rules.catalog[id]?.load.rules(in: plan.profile.weightUnit).stepChoicesKg.contains(step) == true else { return plan }
        var plan = plan
        plan.machines[id, default: MachineSettings()].setStep(step)
        return plan
    }

    func settingHeaviest(_ weight: Double?, for id: Exercise.ID, in plan: TrainingPlan) -> TrainingPlan {
        guard rules.catalog[id]?.load.rules.hasPlateStack == true else { return plan }
        var plan = plan
        plan.machines[id, default: MachineSettings()].setHeaviest(weight)
        return plan
    }

    func selectingMachine(_ number: Int?, for id: Exercise.ID, in plan: TrainingPlan) -> TrainingPlan {
        guard rules.catalog[id]?.load.rules.isMachine == true else { return plan }
        var plan = plan
        if let number {
            plan.machines[id, default: MachineSettings()].select(number)
        } else {
            plan.machines[id, default: MachineSettings()].addMachine()
        }
        return plan
    }

    func emptyBarQuestions(for plan: TrainingPlan, history: [WorkoutLog]) -> [EmptyBarQuestion] {
        rules.catalog.exercises.compactMap { bar in
            guard canAsk(about: bar, plan) else { return nil }
            let isEarned = isEarned(bar, plan, history)
            switch plan.emptyBarAnswers[bar.id] {
            case nil: return isEarned || isExperienced(plan, for: bar) ? EmptyBarQuestion(exercise: bar, isEarned: isEarned) : nil
            case .no: return isEarned ? EmptyBarQuestion(exercise: bar, isEarned: true) : nil
            case .yes, .noToOffer: return nil
            }
        }
    }

    func answering(_ answers: [Exercise.ID: Bool], in plan: TrainingPlan, history: [WorkoutLog]) -> TrainingPlan {
        var plan = plan
        for bar in rules.catalog.exercises {
            guard let answer = answers[bar.id], canAsk(about: bar, plan) else { continue }
            plan.emptyBarAnswers[bar.id] = answer ? .yes : isEarned(bar, plan, history) ? .noToOffer : .no
            if answer { plan = adding(bar, to: plan) }
        }
        return plan
    }

    func alternatives(to id: Exercise.ID, onDay day: TrainingDay.ID, in plan: TrainingPlan, history: [WorkoutLog], hurts: Bool)
        -> [SwapOption]
    {
        guard let current = rules.catalog[id] else { return [] }
        let taken = Set(plan.schedule.days.first { $0.id == day }?.exercises.map(\.exerciseID) ?? []).union([id])
        let limitations = plan.profile.limitations
        let ready = rules.selector.candidates(for: current.muscle, profile: plan.profile, confirmed: plan.confirmed)
            .map { SwapOption(exercise: $0, needsConfirmation: false) }
        let asked = rules.catalog.exercises.filter {
            $0.muscle == current.muscle && $0.needsConfirmation && rules.selector.suits($0, plan.profile)
                && !plan.confirmedBars.contains($0.id)
        }
        let bars = rules.catalog.exercises
            .filter { $0.muscle == current.muscle && canAsk(about: $0, plan) && !plan.confirmedBars.contains($0.id) }
            .filter { isExperienced(plan, for: $0) || isEarned($0, plan, history) }
        // Possible in spite of a protected area, done light and shallow. Never when something hurts now.
        let careful =
            hurts
            ? []
            : rules.catalog.exercises.filter {
                $0.muscle == current.muscle && $0.isChoice(for: limitations) && $0.level <= plan.profile.experience
                    && !plan.confirmed.contains($0.id)
            }
        let options = ready + (bars + asked + careful).map { SwapOption(exercise: $0, needsConfirmation: true) }
        // The group a week is planned with is wider: a leg curl cannot stand in for a hip abduction.
        let present = options.filter {
            !taken.contains($0.id) && $0.exercise.mainMuscle == current.mainMuscle && !(hurts && $0.exercise.isChoice(for: limitations))
        }.enumerated().sorted { lhs, rhs in
            let left = closeness(lhs.element.exercise, current), right = closeness(rhs.element.exercise, current)
            return left == right ? lhs.offset < rhs.offset : left < right
        }.map(\.element)
        return ranked(
            present, insteadOf: id, workout: plan.schedule.days.first { $0.id == day }?.exercises.map(\.exerciseID) ?? [],
            profile: plan.profile, hurts: hurts)
    }

    /// The same movement first, then the order of the model. Without the model the present order stays.
    private func ranked(_ options: [SwapOption], insteadOf id: Exercise.ID, workout: [Exercise.ID], profile: UserProfile, hurts: Bool)
        -> [SwapOption]
    {
        // What hurts is not offered again as another exercise with the same movement.
        let pattern = rules.catalog[id]?.pattern
        let options = hurts ? options.filter { $0.exercise.pattern != pattern } : options
        let order = ranking?.replacements(for: id, in: workout, allowed: options.map(\.id), person: profile, avoidSameMovement: hurts) ?? []
        let known = order.compactMap { next in options.first { $0.id == next } }
        // What the ranking does not know stays a choice, unless the movement hurts.
        let all = known.isEmpty ? options : hurts ? known : known + options.filter { !order.contains($0.id) }
        func sameMovementFirst(_ options: [SwapOption]) -> [SwapOption] {
            options.filter { $0.exercise.pattern == pattern } + options.filter { $0.exercise.pattern != pattern }
        }
        // Exercises that only fill gaps come last.
        return sameMovementFirst(all.filter { $0.exercise.role != .secondary })
            + sameMovementFirst(all.filter { $0.exercise.role == .secondary })
    }

    /// The same movement is closest, then one with as many joints.
    private enum Closeness: Comparable { case samePattern, sameMovement, otherMovement }

    private func closeness(_ exercise: Exercise, _ current: Exercise) -> Closeness {
        if exercise.pattern == current.pattern { return .samePattern }
        return exercise.pattern.movement == current.pattern.movement ? .sameMovement : .otherMovement
    }

    func replacing(_ id: Exercise.ID, with new: Exercise.ID, onDay day: TrainingDay.ID, in plan: TrainingPlan) -> TrainingPlan {
        guard let exercise = rules.catalog[new],
            rules.selector.isAllowed(exercise, for: plan.profile, confirmed: plan.confirmed)
        else { return plan }
        let item = prescribed(exercise, in: plan)
        let days = plan.schedule.days.map { old in
            guard old.id == day, !old.exercises.contains(where: { $0.exerciseID == new }) else { return old }
            return old.with(rules.order.sorted(old.exercises.map { $0.exerciseID == id ? item : $0 }, first: plan.wishes.emphasis))
        }
        var next = plan
        next.schedule = WeekSchedule(days: days)
        return next
    }

    /// Takes the first place in the week that trains the same muscle without a bar. The other days stay as they are.
    private func adding(_ bar: Exercise, to plan: TrainingPlan) -> TrainingPlan {
        guard !plan.schedule.days.flatMap(\.exercises).contains(where: { $0.exerciseID == bar.id }) else { return plan }
        for day in plan.schedule.days {
            let old = day.exercises.first { item in
                rules.catalog[item.exerciseID].map { $0.muscle == bar.muscle && $0.equipment != .barbell } ?? false
            }
            if let old { return replacing(old.exerciseID, with: bar.id, onDay: day.id, in: plan) }
        }
        return plan
    }

    /// Protected areas and equipment always win over an answer.
    private func canAsk(about bar: Exercise, _ plan: TrainingPlan) -> Bool {
        bar.load.rules.emptyBarKg != nil && rules.selector.suits(bar, plan.profile)
            && rules.selector.isBarTooHeavy(bar, for: plan.profile)
    }

    private func isExperienced(_ plan: TrainingPlan, for bar: Exercise) -> Bool { bar.level <= plan.profile.experience }

    /// The dumbbell version was done well with clearly more than the weight of the bar.
    private func isEarned(_ bar: Exercise, _ plan: TrainingPlan, _ history: [WorkoutLog]) -> Bool {
        let lighter = rules.catalog.exercises.filter { $0.barVersion == bar.id }
        return lighter.contains { exercise in
            let lifted = history.lazy.compactMap { workout -> Double? in
                guard let machine = workout.exercises.first(where: { $0.exerciseID == exercise.id })?.machineNumber,
                    let result = ExerciseResult(of: exercise.id, machine: machine, in: workout)
                else { return nil }
                guard workout.effort != .hard, result.isReached else { return 0 }
                return (result.weightKg ?? 0) * (exercise.isLoadPerHand ? LoadRules.numberOfHands : 1)
            }
            return rules.starting.isReadyForBar(lifted: Array(lifted.prefix(rules.starting.workoutsBeforeBarbell)), bar: bar.load)
        }
    }
}
