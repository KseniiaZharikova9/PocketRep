import Foundation
import Testing
@testable import PocketRep

/// From the log of a finished block to the plan of the next one.
struct NewBlockTests {
    private enum Sample {
        static let workoutsPerWeek = 3
        static let reps = 10
        static let start = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private let rules: TrainingRules
    private let editor: TrainingPlanEditor
    private let advisor: NewBlockAdvisor
    private let builder: NextWorkoutBuilder

    init() throws {
        rules = try .test()
        editor = TrainingPlanEditor(rules: rules)
        advisor = NewBlockAdvisor(rules: rules, editor: editor)
        builder = try .test()
    }

    /// What was lifted: exercise, block and how many workouts were done with it before.
    private typealias Lift = (Exercise, _ block: Int, _ workout: Int) -> SetLog

    /// Newest first. Every day of every week was done, one workout every second or third day.
    private func history(_ plan: TrainingPlan, blocks: Int, pauseBeforeBlock: [Int: Int] = [:], lift: Lift) throws -> [WorkoutLog] {
        var log: [WorkoutLog] = [], done: [Exercise.ID: Int] = [:], pause = 0
        for block in 1...blocks {
            pause += pauseBeforeBlock[block] ?? 0
            for week in 1...PlanConstants.weeksInTrainingBlock {
                for (index, day) in plan.schedule.days.enumerated() {
                    let weeks = (block - 1) * PlanConstants.weeksInTrainingBlock + week - 1
                    let days = weeks * TimeConstants.daysPerWeek + index * TimeConstants.daysPerWeek / plan.schedule.days.count + pause
                    let date = Sample.start.addingTimeInterval(Double(days) * TimeConstants.secondsPerDay)
                    let exercises = try day.exercises.map { item in
                        let exercise = try #require(rules.catalog[item.exerciseID]), count = done[item.exerciseID, default: 0]
                        done[item.exerciseID] = count + 1
                        return ExerciseLog(
                            exerciseID: item.exerciseID, sets: Array(repeating: lift(exercise, block, count), count: item.sets))
                    }
                    log.append(
                        WorkoutLog(
                            position: WorkoutPosition(block: block, week: week, day: day.id), startedAt: date, finishedAt: date,
                            exercises: exercises))
                }
            }
        }
        return log.reversed()
    }

    private func plan(_ profile: UserProfile = UserProfile(experience: .intermediate), after blocks: Int) throws -> TrainingPlan {
        var plan = try TrainingPlan.sample(profile)
        (plan.block, plan.stage) = (blocks, blocks)
        if profile.experience != .beginner {
            plan.blockAnswers.beginLevel(on: Sample.start.addingTimeInterval(Double(blocks * 42 - 30) * TimeConstants.secondsPerDay))
        }
        return plan
    }

    private func end(of history: [WorkoutLog]) throws -> Date {
        try #require(history.first).finishedAt.addingTimeInterval(2 * TimeConstants.secondsPerDay)
    }

    private func same(_ exercise: Exercise) -> SetLog {
        SetLog(count: Sample.reps, weightKg: exercise.usesWeight ? (exercise.load == .assistance ? 20 : 40) : nil)
    }

    /// Better every time.
    private func growing(_ exercise: Exercise, _ workout: Int) -> SetLog {
        SetLog(count: Sample.reps + workout, weightKg: same(exercise).weightKg)
    }

    @Test func whoGetsBetterIsNotAskedAnything() throws {
        let plan = try plan(after: 3), log = try history(plan, blocks: 3) { exercise, _, workout in growing(exercise, workout) }
        #expect(advisor.offer(for: plan, history: log, now: try end(of: log)) == nil)
    }

    @Test func standstillOffersTwoLighterStartsAndUndoTakesThemBack() throws {
        let plan = try plan(after: 3), log = try history(plan, blocks: 3) { exercise, _, _ in same(exercise) }, now = try end(of: log)
        let offer = try #require(advisor.offer(for: plan, history: log, now: now))
        #expect(offer.exercises.count == rules.progress?.mostChanges)
        let first = try #require(offer.exercises.first)
        guard case .lighterStart(let id, let weight) = first.change, case .standstill(let weeks) = first.reason else {
            Issue.record("\(first)")
            return
        }
        #expect(weeks >= 6)

        let answer = NewBlockAnswer(offer: offer, acceptedExercises: [id])
        let next = editor.startingNextBlock(plan, with: answer, history: log, on: now)
        #expect(next.block == 4 && next.stage == 4 && next.schedule.days.map(\.id) == plan.schedule.days.map(\.id))
        #expect(next.changes.first?.changes == [first.change])
        #expect(advisor.offer(for: next, history: log, now: now)?.exercises.contains { $0.exercise == id } != true)
        #expect(try suggestion(id, next, log, now).weightKg == weight && suggestion(id, next, log, now).reason == .lighterStart)
        #expect(try suggestion(id, plan, log, now).weightKg == 40)

        let undone = editor.undoing(in: next)
        #expect(undone == editor.startingNextBlock(plan, with: NewBlockAnswer(offer: offer), history: log, on: now))
        #expect(undone.blockAnswers.lighterStarts.isEmpty && undone.block == 4)
        #expect(undone.blockAnswers.exercises.allSatisfy { $0.answer == .declined })
    }

    private func suggestion(_ id: Exercise.ID, _ plan: TrainingPlan, _ log: [WorkoutLog], _ now: Date) throws -> WeightSuggestion {
        let exercise = try #require(rules.catalog[id])
        return builder.weightSuggestion(
            for: editor.prescribed(exercise, in: plan), exercise: exercise, plan: plan, history: log, loadReduction: nil, now: now)
    }

    /// After the first workout with the lighter weight, everything goes on from there.
    @Test func theLighterStartCountsOnce() throws {
        var plan = try plan(after: 3)
        let id = try #require(plan.schedule.days.first?.exercises.map(\.exerciseID).first { rules.catalog[$0]?.load == .stack })
        var log = try history(plan, blocks: 3) { exercise, _, _ in same(exercise) }
        let now = try end(of: log)
        plan.block = 4
        plan.blockAnswers.lighterStarts[id] = BlockAnswers.LighterStart(weightKg: 35, machine: 1, date: now)
        #expect(try suggestion(id, plan, log, now).weightKg == 35)
        let later = now.addingTimeInterval(TimeConstants.secondsPerDay)
        log.insert(
            WorkoutLog(
                position: WorkoutPosition(block: 4, week: 1, day: 1), startedAt: later, finishedAt: later,
                exercises: [ExerciseLog(exerciseID: id, sets: Array(repeating: SetLog(count: 10, weightKg: 35), count: 3))]), at: 0)
        let next = try suggestion(id, plan, log, later.addingTimeInterval(TimeConstants.secondsPerDay))
        #expect(next.weightKg == 35 && next.reason != .lighterStart)
    }

    @Test func nothingChangesWithoutAnAnswerAndTheAnswerIsKept() throws {
        let plan = try plan(after: 3), log = try history(plan, blocks: 3) { exercise, _, _ in same(exercise) }, now = try end(of: log)
        let offer = try #require(advisor.offer(for: plan, history: log, now: now))
        let next = editor.startingNextBlock(plan, with: NewBlockAnswer(offer: offer), history: log, on: now)
        #expect(next.schedule == editor.startingNextBlock(plan).schedule && next.changes == plan.changes)
        // The same ones are not offered again at once.
        let again = advisor.offer(for: next, history: log, now: now)?.exercises.map(\.exercise) ?? []
        #expect(Set(again).isDisjoint(with: offer.exercises.map(\.exercise)))
    }

    @Test func onlyABreakWithoutAnyWorkoutStartsTheCountAgain() throws {
        let plan = try plan(after: 2)
        let log = try history(plan, blocks: 2) { exercise, _, _ in same(exercise) }
        let paused = try history(plan, blocks: 2, pauseBeforeBlock: [2: 21]) { exercise, _, _ in same(exercise) }
        #expect(advisor.offer(for: plan, history: log, now: try end(of: log)) != nil)
        let offers = advisor.offer(for: plan, history: paused, now: try end(of: paused))?.exercises ?? []
        #expect(!offers.contains { if case .lighterStart = $0.change { true } else { false } })
        // Trained, but not logged: no break.
        var trained = plan
        trained.unloggedBreaks = [try #require(paused.first { $0.position.block == 1 }).id]
        #expect(advisor.offer(for: trained, history: paused, now: try end(of: paused))?.exercises.count == 2)
    }

    /// With nothing standing still, every second block starts without a question.
    @Test func onlyAStandstillIsAskedAboutInTwoBlocksInARow() throws {
        var plan = try planWithAssistedPullUp(.intermediate, after: 2)
        let withoutHelp = try history(plan, blocks: 2) { exercise, _, workout in
            exercise.load == .assistance ? SetLog(count: min(12 + workout, 20), weightKg: 0) : growing(exercise, workout)
        }
        let standing = try history(plan, blocks: 2) { exercise, _, _ in same(exercise) }
        func isAsked(_ log: [WorkoutLog]) throws -> Bool { advisor.offer(for: plan, history: log, now: try end(of: log)) != nil }
        #expect(try isAsked(withoutHelp) && isAsked(standing))
        plan.blockAnswers.lastAskedInStage = 2
        #expect(try !isAsked(withoutHelp) && isAsked(standing))
        plan.blockAnswers.lastAskedInStage = 1
        #expect(try isAsked(withoutHelp))
    }

    @Test func swapsKeepTheMuscleAndAreNewInTheWeek() throws {
        var plan = try plan(after: 5)
        for id in Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID)) { plan.blockAnswers.note(.lighter, for: id, stage: 3) }
        let log = try history(plan, blocks: 5) { exercise, _, _ in same(exercise) }
        let offers = try #require(advisor.offer(for: plan, history: log, now: try end(of: log))).exercises
        let week = Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID))
        #expect(offers.count == 2)
        var muscles: [MainMuscle] = []
        for offer in offers {
            guard case .replace(let old, let new) = offer.change, let from = rules.catalog[old], let to = rules.catalog[new] else {
                Issue.record("\(offer)")
                continue
            }
            #expect(from.mainMuscle == to.mainMuscle && !week.contains(new) && to.role == .main)
            muscles.append(from.mainMuscle)
        }
        #expect(Set(muscles).count == muscles.count)
    }

    // MARK: Top of the equipment

    private func planWithAssistedPullUp(_ experience: Experience, after blocks: Int) throws -> TrainingPlan {
        let plan = try plan(UserProfile(experience: experience), after: blocks)
        let day = try #require(
            plan.schedule.days.first { $0.exercises.contains { rules.catalog[$0.exerciseID]?.mainMuscle == .back } })
        let old = try #require(day.exercises.first { rules.catalog[$0.exerciseID]?.mainMuscle == .back }).exerciseID
        return day.exercises.contains { $0.exerciseID == "assisted-pull-up" }
            ? plan : editor.replacing(old, with: "assisted-pull-up", onDay: day.id, in: plan)
    }

    @Test(arguments: [Experience.beginner, .intermediate]) func withoutHelpAPullUpIsNext(experience: Experience) throws {
        let plan = try planWithAssistedPullUp(experience, after: 2)
        let log = try history(plan, blocks: 2) { exercise, _, workout in
            exercise.load == .assistance ? SetLog(count: min(12 + workout, 20), weightKg: 0) : growing(exercise, workout)
        }
        let once = try #require(advisor.offer(for: plan, history: log, now: try end(of: log))).exercises
            .filter { $0.exercise == "assisted-pull-up" }
        #expect(once.map(\.change) == [.replace("assisted-pull-up", with: "pull-up")] && once.map(\.reason) == [.noHelpNeeded])
        #expect(once.first?.isHarder == (experience == .beginner))
        let answer = NewBlockAnswer(offer: .changes(once), acceptedExercises: ["assisted-pull-up"])
        let next = editor.startingNextBlock(plan, with: answer, history: log, on: try end(of: log))
        #expect(next.schedule.days.flatMap(\.exercises).contains { $0.exerciseID == "pull-up" })
        #expect(next.blockAnswers.last(for: "pull-up") { $0 == .swap }?.stage == 3)
        // Undo ends with the first workout. The way back after it is a swap.
        let day = try #require(next.schedule.days.first { $0.exercises.contains { $0.exerciseID == "pull-up" } }).id
        let tried = try history(next, blocks: 3) { exercise, _, workout in growing(exercise, workout) }
        let options = editor.alternatives(to: "pull-up", onDay: day, in: next, history: tried, hurts: false)
        #expect(options.contains { $0.id == "assisted-pull-up" })
        // Undone, it is no longer a confirmed exercise either.
        #expect(!editor.undoing(in: next).confirmed.contains("pull-up"))
    }

    @Test func repsGoOnWhereNoWeightIsLeft() throws {
        let plan = try planWithAssistedPullUp(.intermediate, after: 2)
        func next(_ id: Exercise.ID, _ reps: Int, _ weight: Double, _ plan: TrainingPlan) throws -> WeightSuggestion {
            // As planned, so the suggestion goes on from these repetitions.
            let log = try history(plan, blocks: 1) { _, _, _ in SetLog(count: reps, weightKg: weight) }.map { workout in
                var workout = workout
                workout.record = WorkoutRecord(
                    items: workout.exercises.map { exercise in
                        WorkoutRecord.Item(
                            exerciseID: exercise.exerciseID, machine: 1,
                            sets: exercise.sets.map {
                                WorkoutRecord.SetRecord(
                                    kind: .working, plannedCount: $0.count, count: $0.count, weightKg: $0.weightKg, outcome: .done)
                            })
                    })
                return workout
            }
            return try suggestion(id, plan, log, end(of: log))
        }
        #expect(try next("assisted-pull-up", 20, 0, plan).reason == .atTheTop)
        // On a machine only after the user said that it ends here.
        let id = try #require(
            plan.schedule.days.flatMap(\.exercises).map(\.exerciseID).first {
                rules.catalog[$0]?.load == .stack && !rules.scheme.isSmall($0)
            })
        let ends = editor.settingHeaviest(100, for: id, in: plan)
        #expect(try next(id, 20, 100, plan).weightKg ?? 0 > 100)
        #expect(try next(id, 20, 100, ends).weightKg == 100 && next(id, 20, 100, ends).reason == .atTheTop)
        #expect(try next(id, 20, 95, ends).weightKg == 100)
        #expect(editor.settingHeaviest(nil, for: id, in: ends).machine(for: id).heaviest(of: 1) == nil)
        #expect(editor.selectingMachine(nil, for: id, in: ends).machine(for: id).heaviest(of: 2) == nil)
    }

    @Test func theHeaviestSettingNeverMakesASetHeavier() throws {
        let exercise = try #require(rules.catalog["leg-press"]), steps = WeightSteps(exercise, step: 5, heaviest: 100)
        #expect(steps.harder(95) == 100 && steps.harder(100) == 100 && steps.harder(90, by: 4) == 100 && !steps.canGetHarder(from: 100))
        #expect(steps.harder(98) == 100 && steps.easier(100) == 95)
        for weight in stride(from: 50.0, through: 100, by: 5) {
            let sets = rules.scheme.sets(
                of: exercise.id, weightKg: weight, mode: .rising, count: 3, person: .init(age: 30, goal: .muscle), steps: steps)
            #expect(sets.allSatisfy { ($0.weightKg ?? 0) <= 100 })
        }
    }

    // MARK: Level

    @Test func theLevelIsAskedAloneAndANoWaitsTwoBlocks() throws {
        let plan = try plan(UserProfile(experience: .beginner), after: 3)
        let log = try history(plan, blocks: 3) { exercise, block, _ in
            SetLog(
                count: Sample.reps, weightKg: same(exercise).weightKg.map { exercise.load == .assistance ? $0 - 5 : $0 + Double(block) * 5 }
            )
        }
        let now = try end(of: log)
        let offer = try #require(advisor.offer(for: plan, history: log, now: now))
        guard case .level(let level) = offer else {
            Issue.record("\(offer)")
            return
        }
        #expect(level.next == .intermediate && level.months >= 3)
        let no = editor.startingNextBlock(plan, with: NewBlockAnswer(offer: offer), history: log, on: now)
        #expect(no.profile.experience == .beginner && no.blockAnswers.levelDeclined == .init(stage: 4, times: 1))
        func isAsked(_ plan: TrainingPlan) -> Bool {
            if case .level = advisor.offer(for: plan, history: log, now: now) { true } else { false }
        }
        #expect(!isAsked(no))
        #expect(isAsked(editor.startingNextBlock(no)))

        let yes = editor.startingNextBlock(plan, with: NewBlockAnswer(offer: offer, acceptsLevel: true), history: log, on: now)
        #expect(yes.profile.experience == .intermediate && yes.block == 4 && yes.blockAnswers.levelSince == now)
        #expect(yes.blockAnswers.levelDeclined == nil && !isAsked(yes))
        #expect(editor.undoing(in: yes) == no)
    }

    @Test func aLongBreakStartsTheMonthsAgain() throws {
        let plan = try plan(UserProfile(experience: .beginner), after: 4)
        let log = try history(plan, blocks: 4, pauseBeforeBlock: [4: 56]) { exercise, _, workout in
            SetLog(count: Sample.reps, weightKg: 40 + Double(workout))
        }
        if case .level = advisor.offer(for: plan, history: log, now: try end(of: log)) { Issue.record("asked after one block") }
    }

    // MARK: Coming back

    /// It was out of the plan for a block, so its old weight is not simply taken again.
    @Test func anExerciseThatComesBackStartsEasier() throws {
        let plan = try plan(after: 1)
        let id = try #require(plan.schedule.days.first?.exercises.map(\.exerciseID).first { rules.catalog[$0]?.load == .stack })
        let first = try history(plan, blocks: 1) { _, _, _ in SetLog(count: 10, weightKg: 100) }
        let second = try history(plan, blocks: 2) { _, _, _ in SetLog(count: 10, weightKg: 100) }.map { workout in
            var workout = workout
            if workout.position.block == 2 { workout.exercises.removeAll { $0.exerciseID == id } }
            return workout
        }
        var next = plan
        next.block = 3
        let back = try suggestion(id, next, second, end(of: second))
        #expect(back.weightKg ?? 0 < 100 && back.reason == .easyReturn && back.mode == .hold)
        next.block = 2
        #expect(try suggestion(id, next, first, end(of: first)).weightKg ?? 0 >= 100)
    }

    // MARK: Age and body weight

    @Test func theAgeGrowsOnlyWithANewBlock() throws {
        var plan = try plan(UserProfile(age: 49, experience: .intermediate), after: 1)
        let log = try history(plan, blocks: 1) { exercise, _, workout in growing(exercise, workout) }
        let year = Calendar(identifier: .gregorian).component(.year, from: Sample.start)
        #expect(plan.birthYear(history: log, now: .now) == year - 49)
        let later = Sample.start.addingTimeInterval(366 * TimeConstants.secondsPerDay)
        plan = editor.startingNextBlock(plan, with: .nothing, history: log, on: later)
        #expect(plan.profile.age == 50 && plan.profile.birthYear == year - 49)
        let issues = PlanValidator(rules: rules).issues(in: plan.schedule, for: plan.profile, confirmed: plan.confirmed)
        #expect(issues.isEmpty)
        let corrected = try #require(editor.changing([.birthYear(year - 50)], in: plan, history: log, on: later))
        #expect(corrected.profile.age == 51 && corrected.block == plan.block && editor.undoing(in: corrected) == plan)
    }

    @Test(arguments: [50.0, 45, 40]) func lessBodyWeightNeverBlocksThePlan(weight: Double) throws {
        let profile = UserProfile(weightKg: 90, sex: .male, goal: .strength, experience: .advanced)
        let plan = try plan(profile, after: 1), log = try history(plan, blocks: 1) { exercise, _, workout in growing(exercise, workout) }
        let now = try end(of: log)
        let changed = try #require(editor.changing([.bodyWeight(weight)], in: plan, history: log, on: now))
        #expect(changed.profile.weightKg == weight && changed.profile.weightCheckedAt == now && changed.schedule == plan.schedule)
        let next = editor.startingNextBlock(plan, with: NewBlockAnswer(bodyWeightKg: weight), history: log, on: now)
        #expect(next.profile.weightKg == weight)
        #expect(PlanValidator(rules: rules).issues(in: next.schedule, for: next.profile, confirmed: next.confirmed).isEmpty)
    }

    @Test func theBodyWeightIsAskedAboutAfterHalfAYear() throws {
        var plan = try plan(after: 1)
        let log = try history(plan, blocks: 1) { exercise, _, _ in same(exercise) }
        func isOld(after days: Int) -> Bool {
            builder.isBodyWeightOld(
                plan: plan, history: log, now: Sample.start.addingTimeInterval(Double(days) * TimeConstants.secondsPerDay))
        }
        #expect(!isOld(after: 179) && isOld(after: 181))
        plan.profile.weightCheckedAt = Sample.start.addingTimeInterval(180 * TimeConstants.secondsPerDay)
        #expect(!isOld(after: 181) && isOld(after: 361))
    }
}
