import Foundation
@testable import PocketRep

/// Years of workouts of an invented person, with the real rules of the app and a real calendar.
/// Every new rule can be checked with it: the same person and seed always train the same way.
struct YearsOfTraining {
    private enum Habits {
        static let chanceOfLateWorkout = 0.08
        static let daysLate = 1...4
        static let chanceOfTrainingAfterMidnight = 0.05
        static let hoursToMidnight = 5
        static let workoutInMinutes = 55
        static let repsLeftForTheMiddleAnswer = (few: 2, some: 4, many: 6)
    }

    /// What the person says at the start of a block.
    enum Answers: String, CaseIterable, Encodable, Sendable {
        /// As before the app asked anything.
        case notAsked
        case acceptsEverything, declinesEverything
    }

    enum Problem: Equatable {
        case blockDidNotStart(Int)
        case planIsNotAllowed(block: Int, [PlanIssue])
        case breakWithoutPause(day: Int)
        case weightIsImpossible(Exercise.ID, Double)
    }

    /// One exercise in one workout.
    struct Result {
        let day: Int, weightKg: Double?, planned: Int, done: Int, missedInLast: Int, reason: WeightSuggestion.Reason
        /// Made easier on purpose, so it says nothing about progress.
        let isEasy: Bool
        let liftedKg: Double
        /// The weight and the usual repetitions, as a share of what is possible on an ordinary day. Nil without a weight.
        let shareOfMaximum: Double?
    }

    let person: InventedPerson
    let answers: Answers
    let catalog: ExerciseCatalog
    private(set) var plan: TrainingPlan
    /// Newest first.
    private(set) var history: [WorkoutLog] = []
    private(set) var results: [Exercise.ID: [Result]] = [:]
    private(set) var problems: [Problem] = []
    /// One for each block that began with a question.
    private(set) var offers: [NewBlockOffer] = []

    private let builder: NextWorkoutBuilder
    private let editor: TrainingPlanEditor
    private let advisor: NewBlockAdvisor
    private let validator: PlanValidator
    private let calendar: Calendar
    private var strength: InventedStrength
    private var random: RepeatableRandom

    init(_ person: InventedPerson, answers: Answers, seed: UInt64, calendar: Calendar) async throws {
        self.person = person
        self.answers = answers
        self.calendar = calendar
        let rules = try TrainingRules.test()
        catalog = rules.catalog
        builder = NextWorkoutBuilder(rules: rules, predictor: PersonalAbilityAdapter(), calendar: calendar)
        editor = TrainingPlanEditor(rules: rules)
        advisor = NewBlockAdvisor(rules: rules, editor: editor, dayCounter: CalendarDays(calendar: calendar))
        validator = PlanValidator(rules: rules)
        plan = TrainingPlan(
            profile: person.profile, schedule: try await TrainingPlanBuilder.withModel(rules).makeSchedule(for: person.profile))
        strength = InventedStrength(person)
        random = RepeatableRandom(seed: seed)
    }

    mutating func train(from start: Date, days: Int) throws {
        var day = 0, last = 0
        while day < days {
            if let pause = person.breaks.first(where: { $0.afterDay > last && $0.afterDay <= day }) { day += pause.days }
            if random.happens(withChance: Habits.chanceOfLateWorkout) { day += Int.random(in: Habits.daysLate, using: &random) }
            let isLate = random.happens(withChance: Habits.chanceOfTrainingAfterMidnight)
            guard let date = calendar.date(byAdding: .day, value: day, to: start),
                let now = calendar.date(byAdding: .hour, value: isLate ? Habits.hoursToMidnight : 0, to: date)
            else { return }
            strength.rested(days: day - last)
            startNextBlockIfDone(now: now)
            answerBarQuestions()
            guard try trainOnce(day: day, now: now) else { return }
            last = day
            day += daysToNextWorkout
        }
    }

    /// Two or three days apart, or a bit more often.
    private var daysToNextWorkout: Int {
        let trainingDays = person.profile.daysPerWeek, number = history.count - 1
        let week = (0...trainingDays).map { $0 * TimeConstants.daysPerWeek / trainingDays }
        return week[number % trainingDays + 1] - week[number % trainingDays]
    }

    private mutating func startNextBlockIfDone(now: Date) {
        guard BlockProgress(plan: plan, workouts: history).currentWeek == nil else { return }
        plan = editor.startingNextBlock(plan, with: answer(now: now), history: history, on: now)
        if BlockProgress(plan: plan, workouts: history).currentWeek != 1 { problems.append(.blockDidNotStart(plan.block)) }
        let issues = validator.issues(in: plan.schedule, for: plan.profile, confirmed: plan.confirmed)
        if !issues.isEmpty { problems.append(.planIsNotAllowed(block: plan.block, issues)) }
    }

    private mutating func answer(now: Date) -> NewBlockAnswer {
        guard answers != .notAsked, let offer = advisor.offer(for: plan, history: history, now: now) else { return .nothing }
        offers.append(offer)
        let accepts = answers == .acceptsEverything
        return NewBlockAnswer(
            offer: offer, acceptedExercises: accepts ? Set(offer.exercises.map(\.exercise)) : [], acceptsLevel: accepts)
    }

    /// Takes every bar that is offered.
    private mutating func answerBarQuestions() {
        let bars = editor.emptyBarQuestions(for: plan, history: history).map { ($0.exercise.id, true) }
        guard !history.isEmpty, !bars.isEmpty else { return }
        plan = editor.answering(Dictionary(bars) { first, _ in first }, in: plan, history: history)
    }

    /// - Returns: false when the app has no next workout.
    private mutating func trainOnce(day: Int, now: Date) throws -> Bool {
        let progress = BlockProgress(plan: plan, workouts: history)
        guard let next = progress.nextDay, let week = progress.currentWeek else {
            problems.append(.blockDidNotStart(plan.block))
            return false
        }
        let reduction = builder.loadReduction(plan: plan, history: history, now: now)
        if person.breaks.isEmpty, reduction?.parts.contains(where: \.isReturn) == true { problems.append(.breakWithoutPause(day: day)) }
        var draft = builder.draft(
            for: next, position: WorkoutPosition(block: plan.block, week: week, day: next.id), plan: plan, history: history,
            personal: .none, now: now)
        for index in draft.entries.indices { train(&draft.entries[index], reduction, day: day, now: now) }
        let end = calendar.date(byAdding: .minute, value: Habits.workoutInMinutes, to: now) ?? now
        history.insert(draft.log(finishedAt: end), at: 0)
        return true
    }

    // MARK: One exercise

    private mutating func train(_ entry: inout WorkoutDraft.Entry, _ reduction: LoadReduction?, day: Int, now: Date) {
        guard let exercise = catalog[entry.exerciseID], let planned = entry.planned else { return }
        let suggestion = builder.weightSuggestion(
            for: planned, exercise: exercise, plan: plan, history: history, loadReduction: reduction, now: now)
        let isNew = exercise.usesWeight && results[exercise.id] == nil
        let first = builder.starting.firstWeight(for: exercise, profile: plan.profile, stepKg: nil)
        var today = strength.today(exercise, firstWeightKg: first, random: &random)
        for index in entry.sets.indices where !entry.sets[index].isWarmUp {
            let set = entry.sets[index], most = today.possibleCount(weightKg: set.weightKg)
            entry.sets[index].count = max(min(set.count, most), 1)
            entry.sets[index].isDone = true
            if set.role == .middle, person.answersRepsLeft { entry.repsInReserveAnswer = answer(repsLeft: most - set.count) }
            today.didSet()
            if isNew, entry.working.count(where: \.isDone) == 1 {
                correctWeight(&entry, exercise, suggestion, repsLeft: most - set.count)
            }
        }
        strength.trained(exercise)
        note(entry, exercise, suggestion, isEasy: reduction?.isEasy ?? false, maximum: today.maximum, day: day)
    }

    private func answer(repsLeft: Int) -> RepsInReserveAnswer {
        RepsInReserveAnswer(rawValue: min(max(repsLeft, 0), RepsInReserveAnswer.many.rawValue)) ?? .many
    }

    /// The question after the first set of a new exercise, as the workout screen handles it.
    private func correctWeight(_ entry: inout WorkoutDraft.Entry, _ exercise: Exercise, _ suggestion: WeightSuggestion, repsLeft: Int) {
        guard let middle = entry.sets.first(where: { $0.role == .middle }), let weight = middle.weightKg,
            let first = entry.working.first(where: \.isDone)
        else { return }
        let limits = Habits.repsLeftForTheMiddleAnswer
        let answer: FirstSetAnswer =
            repsLeft < limits.few ? .zeroToOne : repsLeft < limits.some ? .twoToThree : repsLeft < limits.many ? .fourToFive : .sixOrMore
        let steps = WeightSteps(exercise, bodyWeightKg: plan.profile.weightKg)
        let next = builder.firstSetCorrection.corrected(
            SetLog(count: middle.count, weightKg: weight), after: SetLog(count: first.count, weightKg: first.weightKg), answer: answer,
            steps: steps)
        let sets = builder.scheme.sets(
            of: exercise.id, weightKg: next.weightKg ?? weight, mode: suggestion.mode, count: entry.working.count,
            extraReps: suggestion.extraReps + next.count - middle.count,
            person: .init(age: plan.profile.age, goal: plan.profile.goal), steps: steps)
        for index in entry.sets.indices where !entry.sets[index].isDone && !entry.sets[index].isWarmUp {
            if let set = sets.first(where: { $0.role == entry.sets[index].role }) { entry.sets[index].suggest(set) }
        }
    }

    private mutating func note(
        _ entry: WorkoutDraft.Entry, _ exercise: Exercise, _ suggestion: WeightSuggestion, isEasy: Bool, maximum: Double, day: Int
    ) {
        guard let last = entry.working.last else { return }
        let deciding = entry.working.first { $0.role == .middle } ?? last
        if let weight = deciding.weightKg, !(0...WorkoutConstants.heaviestWeightThatCanBeEnteredInKg).contains(weight) {
            problems.append(.weightIsImpossible(exercise.id, weight))
        }
        let lifted = deciding.weightKg.map { InventedStrength.liftedKg(exercise, $0, bodyWeightKg: plan.profile.weightKg) }
        let usual = builder.scheme.usualReps(of: exercise.id, for: .init(age: plan.profile.age, goal: plan.profile.goal))
        results[exercise.id, default: []].append(
            Result(
                day: day, weightKg: deciding.weightKg, planned: deciding.plannedCount ?? deciding.count, done: deciding.count,
                missedInLast: (last.plannedCount ?? last.count) - last.count, reason: suggestion.reason, isEasy: isEasy,
                liftedKg: lifted ?? 0, shareOfMaximum: lifted.map { InventedStrength.maximum(liftedKg: $0, reps: usual) / maximum }))
    }
}
