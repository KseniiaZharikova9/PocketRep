import Foundation
import Testing
@testable import PocketRep

struct FirstSetCorrectionTests {
    private static let lightAnswers: [FirstSetAnswer] = [.fourToFive, .sixOrMore]

    private func corrected(_ planned: SetLog, after done: SetLog, _ answer: FirstSetAnswer, _ steps: WeightSteps) throws -> SetLog {
        try NextWorkoutBuilder.test().firstSetCorrection.corrected(planned, after: done, answer: answer, steps: steps)
    }

    @Test func theWeightGoesUpWhenTheFirstSetShowsThatItIsPossible() throws {
        let set = SetLog(count: 10, weightKg: 50)
        let next = try corrected(set, after: SetLog(count: 12, weightKg: 50), .sixOrMore, WeightSteps(.stack, step: 5))
        #expect(next == SetLog(count: 10, weightKg: 55))
    }

    /// The next set is heavier by plan already, and a light first set does not show that even more is possible.
    @Test(arguments: lightAnswers)
    func thePlannedWeightStaysWithoutProof(answer: FirstSetAnswer) throws {
        let set = SetLog(count: 10, weightKg: 30)
        #expect(try corrected(set, after: SetLog(count: 12, weightKg: 25), answer, WeightSteps(.stack, step: 5)) == set)
    }

    @Test func oneStepIsTakenWhereMoreWouldBeTooMuch() throws {
        let set = SetLog(count: 10, weightKg: 115), done = SetLog(count: 12, weightKg: 100)
        #expect(try corrected(set, after: done, .sixOrMore, WeightSteps(.stack, step: 2.5)) == SetLog(count: 10, weightKg: 117.5))
    }

    @Test func aHeavyFirstSetStillMakesTheNextOneLighter() throws {
        let set = SetLog(count: 10, weightKg: 30), done = SetLog(count: 12, weightKg: 25)
        #expect(try corrected(set, after: done, .zeroToOne, WeightSteps(.stack, step: 5)).weightKg == 25)
        #expect(try corrected(set, after: done, .twoToThree, WeightSteps(.stack, step: 5)) == set)
    }

    /// Less help is more weight: 80 kg of body weight with 40 kg of help.
    @Test func helpGoesDownOnlyWithProof() throws {
        let steps = WeightSteps(.assistance, step: 5, bodyWeightKg: 80), set = SetLog(count: 10, weightKg: 40)
        #expect(try corrected(set, after: SetLog(count: 12, weightKg: 40), .sixOrMore, steps).weightKg == 35)
        #expect(try corrected(set, after: SetLog(count: 12, weightKg: 50), .sixOrMore, steps) == set)
    }

    /// Every exercise and weight: a set that got harder is within the one repetition maximum that the first set shows (Epley).
    @Test(arguments: lightAnswers)
    func aRaisedSetIsAlwaysPossible(answer: FirstSetAnswer) throws {
        let correction = try NextWorkoutBuilder.test().firstSetCorrection
        var raised = 0
        for load in LoadType.allCases where load != .bodyweight && load != .assistance {
            let steps = WeightSteps(load)
            for weight in stride(from: 5.0, through: 120, by: 5) {
                for heavier in [weight, steps.harder(weight, by: 1)] {
                    let planned = SetLog(count: 10, weightKg: heavier)
                    let next = correction.corrected(planned, after: SetLog(count: 12, weightKg: weight), answer: answer, steps: steps)
                    guard next != planned, let nextWeight = next.weightKg else { continue }
                    raised += 1
                    let maximum = weight * (1 + Double(12 + answer.fewestRepsLeft) / 30)
                    #expect(nextWeight * (1 + Double(next.count) / 30) <= maximum + 0.001)
                }
            }
        }
        #expect(raised > 0)
    }
}
