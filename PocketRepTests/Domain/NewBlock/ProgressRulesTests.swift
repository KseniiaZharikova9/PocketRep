import Foundation
import Testing
@testable import PocketRep

/// Every example of the researched rules.
struct ProgressRulesTests {
    private static let cases = ProgressRuleCases.all?.cases
    private let rules: ProgressRules

    init() throws { rules = try #require(try TrainingRules.test().progress) }

    @Test func noExampleIsMissing() throws {
        let cases = try #require(Self.cases)
        #expect(cases.stall.count == 10 && cases.nextStep.count == 13)
        #expect(cases.variety.count == 5 && cases.level.count == 12)
    }

    @Test func theAppUsesTheResearchedNumbers() throws {
        let researched = try #require(ProgressRuleCases.all).rules
        for (name, limit) in researched.stall.limits {
            let used = rules.stall.limit(for: try ProgressRuleCases.experience(name))
            #expect(used.workoutsWithoutNewBest == limit.workoutsWithoutNewBest && used.daysWithoutNewBest == limit.daysWithoutNewBest)
        }
        #expect(rules.stall.lighterShare == researched.stall.first.share && rules.level.breakDays == researched.level.noBreakOfDays)
        let next = rules.level.toIntermediate, last = rules.level.toAdvanced, level = researched.level
        #expect(next.months == level.toIntermediate.months && next.workouts == level.toIntermediate.workouts)
        #expect(next.blocksDone == level.toIntermediate.blocksDone)
        #expect(next.shareRaised == level.toIntermediate.shareOfExercisesWithRaisedWeight)
        #expect(last.months == level.toAdvanced.monthsAsIntermediate && last.workouts == level.toAdvanced.workouts)
        let catalog = try ExerciseCatalog.test()
        for (id, harder) in rules.topOfEquipment.harderWithoutHelp {
            #expect(catalog[id]?.load == .assistance && harder.allSatisfy { catalog[$0]?.muscle == catalog[id]?.muscle })
        }
    }

    @Test(arguments: cases?.stall ?? []) func standstill(example: ProgressRuleCases.StallCase) throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000), cameBack = example.cameBackOnDays.max() ?? 0
        let results = example.newestFirst.filter { $0[0] >= cameBack }.map {
            ExerciseStint.Result(
                date: start.addingTimeInterval($0[0] * TimeConstants.secondsPerDay), block: 1, weightKg: $0[1], liftedKg: $0[1],
                reps: Int($0[2]))
        }
        let standstill = Standstill(ExerciseStint(results: results, blocks: 1, lastWeightKg: nil)) {
            Int($1.timeIntervalSince($0) / TimeConstants.secondsPerDay)
        }
        #expect([Double(standstill.workouts), Double(standstill.days)] == example.workoutsAndDays)
        #expect(standstill.isStall(rules.stall.limit(for: try ProgressRuleCases.experience(example.level))) == example.stalled)
    }

    @Test(arguments: cases?.nextStep ?? []) func nextStep(example: ProgressRuleCases.NextStepCase) {
        let change = example.lastChange.map {
            NextStepRules.Change(answer: $0, blocksAgo: example.blocksSinceLastChange, timesDeclined: example.timesDeclined)
        }
        let step = NextStepRules(stall: rules.stall).step(
            after: change, isStalled: example.stalled, canGoLighter: example.lighterIsPossible, isAtTop: example.atTopOfEquipment)
        #expect(step.map { "\($0)" } == example.offer)
    }

    @Test(arguments: cases?.variety ?? []) func variety(example: ProgressRuleCases.VarietyCase) {
        let now = VarietyRules.Situation(
            blocksInPlan: example.blocksInPlan, hasNewBestInLastBlock: example.newBestLastBlock,
            isMainLiftForStrength: example.mainLiftForStrength, blocksSinceLastOffer: example.blocksSinceLastOffer)
        #expect(VarietyRules(variety: rules.variety).mayBeOffered(now) == example.mayBeOffered)
    }

    @Test(arguments: cases?.level ?? []) func level(example: ProgressRuleCases.LevelCase) throws {
        let now = LevelRules.Situation(
            experience: try ProgressRuleCases.experience(example.level), months: example.months, workouts: example.workouts,
            longestBreakInDays: example.longestBreakDays, blocksDone: example.blocksDone, shareRaised: example.shareRaised,
            blocksSinceNo: example.blocksSinceNo, timesDeclined: example.timesNo)
        #expect(LevelRules(level: rules.level).question(now).map { "\($0)" } == example.ask)
    }

    /// A no only waits. Afterwards the change before it counts again.
    @Test func aNoKeepsTheChangeBeforeIt() {
        var answers = BlockAnswers()
        let steps = NextStepRules(stall: rules.stall), id = "leg-press"
        #expect(steps.lastChange(of: id, in: answers, nextStage: 9) == nil)
        answers.note(.lighter, for: id, stage: 2)
        answers.note(.declined, for: id, stage: 5)
        #expect(steps.lastChange(of: id, in: answers, nextStage: 6) == .init(answer: .declined, blocksAgo: 1, timesDeclined: 1))
        #expect(steps.lastChange(of: id, in: answers, nextStage: 7) == .init(answer: .lighter, blocksAgo: 5))
        #expect(steps.lastChange(of: "back-squat", in: answers, nextStage: 7) == nil)
        // A second no waits longer. Whoever says yes starts from the beginning.
        answers.note(.declined, for: id, stage: 7)
        #expect(steps.lastChange(of: id, in: answers, nextStage: 10)?.timesDeclined == 2)
        #expect(steps.lastChange(of: id, in: answers, nextStage: 11) == .init(answer: .lighter, blocksAgo: 9))
        answers.note(.swap, for: id, stage: 11)
        answers.note(.declined, for: id, stage: 15)
        #expect(steps.lastChange(of: id, in: answers, nextStage: 16)?.timesDeclined == 1)
    }

    @Test(
        arguments: [
            // The nearest real step to 10% less, but at least one step.
            (LoadType.stack, 100.0, nil, 90.0), (.stack, 30, nil, 25), (.stack, 10, nil, nil), (.stack, 5, nil, nil),
            (.barbell, 60, nil, 55),
            (.barbell, 10, nil, nil), (.dumbbells, 12, nil, 10), (.dumbbells, 4, nil, 3), (.dumbbells, 2, nil, nil),
            // With help the body without the help is lifted: 80 - 30 = 50 kg, and 5 kg less of it.
            (.assistance, 30, 80, 35), (.assistance, 0, 80, 10),
        ] as [(LoadType, Double, Double?, Double?)])
    func aLighterStartIsARealWeight(load: LoadType, weight: Double, body: Double?, expected: Double?) throws {
        let steps = WeightSteps(load, bodyWeightKg: body), largest = try SetScheme.test().steps.largestDown
        #expect(steps.restart(from: weight, lighterBy: rules.stall.lighterShare, largestDown: largest) == expected)
    }
}
