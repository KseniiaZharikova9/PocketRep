import Foundation

/// Puts the rules for levels, standstill, equipment and variety together: the level alone, or a few changes.
struct NewBlockAdvisor: NewBlockAdvising {
    private let rules: TrainingRules
    private let editor: any TrainingPlanEditing
    private let blockRules: BlockRules
    private let dayCounter: any DayCounting

    init(
        rules: TrainingRules, editor: any TrainingPlanEditing, blockRules: BlockRules = BlockRules(),
        dayCounter: any DayCounting = CalendarDays()
    ) {
        self.rules = rules
        self.editor = editor
        self.blockRules = blockRules
        self.dayCounter = dayCounter
    }

    func offer(for plan: TrainingPlan, history: [WorkoutLog], now: Date) -> NewBlockOffer? {
        guard let progress = rules.progress, !history.isEmpty else { return nil }
        let changes = changes(progress, plan, history, now)
        let wasJustAsked = plan.blockAnswers.lastAskedInStage.map { plan.stage + 1 - $0 < progress.blocksBetweenQuestions } ?? false
        // A standstill does not wait. The level may take its place then, so that it is not put off for ever.
        if wasJustAsked, !changes.contains(where: \.reason.isStandstill) { return nil }
        if let level = level(progress, plan, history, now) { return .level(level) }
        return changes.isEmpty ? nil : .changes(changes)
    }

    // MARK: Level

    private func level(_ progress: ProgressRules, _ plan: TrainingPlan, _ history: [WorkoutLog], _ now: Date) -> NewBlockOffer.LevelOffer? {
        // After a long break the months are counted anew. Otherwise one break would end the question for ever.
        let sinceBreak = BreakRules.workoutsSinceBreak(
            ofDays: progress.level.breakDays, plan: plan, history: history, dayCounter: dayCounter, now: now)
        let levelSince = plan.blockAnswers.levelSince ?? .distantPast
        let counted = Array(history.prefix(sinceBreak ?? history.count).prefix { $0.finishedAt >= levelSince })
        guard let first = counted.last else { return nil }
        let months = dayCounter.months(from: max(first.startedAt, levelSince), to: now)
        let next = LevelRules(level: progress.level).question(
            LevelRules.Situation(
                experience: plan.profile.experience, months: months, workouts: counted.count, longestBreakInDays: 0,
                blocksDone: Set(counted.map(\.position.block)).count, shareRaised: shareRaised(plan, counted),
                blocksSinceNo: plan.blockAnswers.levelDeclined.map { plan.stage + 1 - $0.stage },
                timesDeclined: plan.blockAnswers.levelDeclined?.times ?? 0))
        return next.map { NewBlockOffer.LevelOffer(next: $0, months: months) }
    }

    /// Of the exercises with a weight, how many were done with more than at first.
    private func shareRaised(_ plan: TrainingPlan, _ history: [WorkoutLog]) -> Double {
        let raised = exercises(of: plan).filter(\.usesWeight).compactMap { exercise -> Bool? in
            let machine = plan.machine(for: exercise.id).current
            let weights = history.compactMap { ExerciseResult(of: exercise.id, machine: machine, in: $0)?.weightKg }
            guard let first = weights.last, let lowest = weights.min(), let highest = weights.max() else { return nil }
            return exercise.load == .assistance ? lowest < first : highest > first
        }
        return raised.isEmpty ? 0 : Double(raised.count { $0 }) / Double(raised.count)
    }

    // MARK: Exercises

    private struct Candidate {
        let exercise: Exercise
        let stint: ExerciseStint
        let standstill: Standstill
        let step: NextStepRules.Step?
        let isAtTop: Bool
        /// It changed lately, or it is light on purpose.
        let isLeftAlone: Bool
    }

    private func changes(_ progress: ProgressRules, _ plan: TrainingPlan, _ history: [WorkoutLog], _ now: Date)
        -> [NewBlockOffer.ExerciseOffer]
    {
        let log = TrainingLogReader(
            plan: plan, history: history, breakDays: progress.stall.breakDays, blockRules: blockRules, dayCounter: dayCounter, now: now)
        let candidates = exercises(of: plan).map { candidate($0, progress, plan, log) }
        let stalled = candidates.filter { $0.step != nil && !$0.isAtTop }.sorted { $0.standstill.days > $1.standstill.days }
        let atTop = candidates.filter { $0.step != nil && $0.isAtTop }
        let recent = log.used(inLastBlocks: progress.variety.blocksNotUsed)
        var offers: [NewBlockOffer.ExerciseOffer] = []
        func add(_ offer: NewBlockOffer.ExerciseOffer?) {
            guard let offer, offers.count < progress.mostChanges, !swapsSameMuscle(offer, as: offers),
                editor.changing((offers + [offer]).map(\.change), in: plan, history: history, on: now) != nil
            else { return }
            offers.append(offer)
        }
        for candidate in stalled { add(offer(for: candidate, progress, plan, history, recent)) }
        for candidate in atTop { add(offer(atTopFor: candidate, progress, plan, history, recent, now)) }
        if let candidate = forVariety(candidates, progress, plan) {
            add(swap(candidate.exercise, for: choices(candidate.exercise, plan, history, recent).first, reason: .variety))
        }
        return offers
    }

    private func candidate(_ exercise: Exercise, _ progress: ProgressRules, _ plan: TrainingPlan, _ log: TrainingLogReader) -> Candidate {
        let stint = log.stint(of: exercise), standstill = Standstill(stint, days: log.days)
        let steps = NextStepRules(stall: progress.stall), isAtTop = isAtTop(exercise, stint, progress, plan)
        let change = steps.lastChange(of: exercise.id, in: plan.blockAnswers, nextStage: plan.stage + 1)
        // Light exercises for a protected area stay light on purpose.
        let isLeftAlone = exercise.adapted(to: plan.profile.limitations).isLightOnly || change.map(steps.isTooSoon(after:)) ?? false
        let step =
            isLeftAlone
            ? nil
            : steps.step(
                after: change, isStalled: standstill.isStall(progress.stall.limit(for: plan.profile.experience)),
                canGoLighter: lighterWeight(exercise, stint, progress, plan) != nil, isAtTop: isAtTop)
        return Candidate(
            exercise: exercise, stint: stint, standstill: standstill, step: step, isAtTop: isAtTop, isLeftAlone: isLeftAlone)
    }

    private func isAtTop(_ exercise: Exercise, _ stint: ExerciseStint, _ progress: ProgressRules, _ plan: TrainingPlan) -> Bool {
        let top = progress.topOfEquipment, steps = steps(exercise, plan)
        let most = rules.scheme.isSmall(exercise.id) ? top.mostRepsOfSmallMuscles : top.mostReps
        let last = stint.results.prefix(top.workouts)
        return last.count == top.workouts && last.allSatisfy { $0.weightKg.map(steps.isAtTheEnd) == true && $0.reps >= most }
    }

    private func steps(_ exercise: Exercise, _ plan: TrainingPlan) -> WeightSteps {
        let machine = plan.machine(for: exercise.id)
        return WeightSteps(
            exercise, step: machine.stepKg, heaviest: machine.heaviest(of: machine.current), bodyWeightKg: plan.profile.weightKg,
            unit: plan.profile.weightUnit)
    }

    private func lighterWeight(_ exercise: Exercise, _ stint: ExerciseStint, _ progress: ProgressRules, _ plan: TrainingPlan) -> Double? {
        stint.lastWeightKg.flatMap {
            steps(exercise, plan).restart(
                from: $0, lighterBy: progress.stall.lighterShare, largestDown: rules.scheme.steps.largestDown)
        }
    }

    // MARK: Offers

    private func offer(
        for candidate: Candidate, _ progress: ProgressRules, _ plan: TrainingPlan, _ history: [WorkoutLog], _ recent: Set<Exercise.ID>
    ) -> NewBlockOffer.ExerciseOffer? {
        let exercise = candidate.exercise, weeks = candidate.standstill.days / TimeConstants.daysPerWeek
        let lighter = lighterWeight(exercise, candidate.stint, progress, plan)
        if candidate.step == .lighter, let lighter {
            return NewBlockOffer.ExerciseOffer(
                exercise: exercise.id, change: .lighterStart(exercise.id, weightKg: lighter), reason: .standstill(weeks: weeks))
        }
        return swap(
            exercise, for: choices(exercise, plan, history, recent).first,
            reason: lighter == nil ? .standstillWithoutLighterStep(weeks: weeks) : .standstillAgain)
    }

    private func offer(
        atTopFor candidate: Candidate, _ progress: ProgressRules, _ plan: TrainingPlan, _ history: [WorkoutLog],
        _ recent: Set<Exercise.ID>, _ now: Date
    ) -> NewBlockOffer.ExerciseOffer? {
        let exercise = candidate.exercise, others = choices(exercise, plan, history, recent)
        guard exercise.load == .assistance else {
            let other = others.first { $0.pattern == exercise.pattern && $0.equipment != exercise.equipment }
            return swap(exercise, for: other, reason: .heaviestSetting)
        }
        let week = Set(exercises(of: plan).map(\.id))
        let harder = progress.topOfEquipment.harderWithoutHelp[exercise.id]?.compactMap { rules.catalog[$0] }.first {
            !week.contains($0.id) && editor.changing([.replace(exercise.id, with: $0.id)], in: plan, history: history, on: now) != nil
        }
        return swap(
            exercise, for: harder ?? others.first, reason: .noHelpNeeded,
            isHarder: harder.map { $0.level > plan.profile.experience } ?? false)
    }

    private func swap(_ exercise: Exercise, for new: Exercise?, reason: NewBlockOffer.ExerciseOffer.Reason, isHarder: Bool = false)
        -> NewBlockOffer.ExerciseOffer?
    {
        new.map {
            NewBlockOffer.ExerciseOffer(
                exercise: exercise.id, change: .replace(exercise.id, with: $0.id), reason: reason, isHarder: isHarder)
        }
    }

    /// The same muscle, new in the week and not used lately. The same movement first, then the order of the ranking.
    private func choices(_ exercise: Exercise, _ plan: TrainingPlan, _ history: [WorkoutLog], _ recent: Set<Exercise.ID>) -> [Exercise] {
        guard let day = plan.schedule.days.first(where: { $0.exercises.contains { $0.exerciseID == exercise.id } }) else { return [] }
        let week = Set(exercises(of: plan).map(\.id))
        return editor.alternatives(to: exercise.id, onDay: day.id, in: plan, history: history, hurts: false)
            .filter { !$0.needsConfirmation && $0.exercise.role == .main && !week.contains($0.id) && !recent.contains($0.id) }
            .map(\.exercise)
    }

    /// The one that has been in the plan longest.
    private func forVariety(_ candidates: [Candidate], _ progress: ProgressRules, _ plan: TrainingPlan) -> Candidate? {
        let variety = VarietyRules(variety: progress.variety)
        let firstOfDays = Set(plan.schedule.days.compactMap(\.exercises.first).map(\.exerciseID))
        let lastOffer = plan.blockAnswers.exercises.map(\.stage).max().map { plan.stage + 1 - $0 }
        return candidates.filter { candidate in
            guard candidate.step == nil, !candidate.isLeftAlone, let best = candidate.stint.best, let newest = candidate.stint.results.first
            else { return false }
            let exercise = candidate.exercise
            return variety.mayBeOffered(
                VarietyRules.Situation(
                    blocksInPlan: candidate.stint.blocks, hasNewBestInLastBlock: best.block == newest.block,
                    isMainLiftForStrength: plan.profile.goal == .strength
                        && (exercise.load == .barbell || firstOfDays.contains(exercise.id)),
                    blocksSinceLastOffer: lastOffer))
        }.max { $0.stint.blocks < $1.stint.blocks }
    }

    private func swapsSameMuscle(_ offer: NewBlockOffer.ExerciseOffer, as offers: [NewBlockOffer.ExerciseOffer]) -> Bool {
        func muscle(_ offer: NewBlockOffer.ExerciseOffer) -> MainMuscle? {
            if case .replace(let id, _) = offer.change { rules.catalog[id]?.mainMuscle } else { nil }
        }
        return muscle(offer).map { new in offers.contains { muscle($0) == new } } ?? false
    }

    private func exercises(of plan: TrainingPlan) -> [Exercise] {
        var seen: Set<Exercise.ID> = []
        return plan.schedule.days.flatMap(\.exercises).map(\.exerciseID).filter { seen.insert($0).inserted }.compactMap {
            rules.catalog[$0]
        }
    }
}
