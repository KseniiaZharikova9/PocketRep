import Foundation
import Testing
@testable import PocketRep

/// Invented people train for years. The normal run has a few months of everybody.
/// Five years and a report: set TEST_RUNNER_LONG_TERM_DIR to a folder, see the README.
struct LongTermTests {
    private static let reportFolder = ProcessInfo.processInfo.environment["LONG_TERM_DIR"].map { URL(filePath: $0) }
    private static let seedsOfReport: [UInt64] = [1, 2, 3]
    private static let daysOfReport = 5 * 365
    /// Two blocks with a break in between, over New Year and a change of the clocks.
    private static let daysOfNormalRun = 150

    struct Run: CustomTestStringConvertible, Sendable {
        let person: InventedPerson, answers: YearsOfTraining.Answers, seed: UInt64
        var testDescription: String { "\(person.name) \(answers.rawValue) \(seed)" }
    }

    private static let runsOfReport = InventedPerson.all.flatMap { person in
        YearsOfTraining.Answers.allCases.flatMap { answers in seedsOfReport.map { Run(person: person, answers: answers, seed: $0) } }
    }

    private func train(_ person: InventedPerson, _ answers: YearsOfTraining.Answers, seed: UInt64, days: Int) throws -> YearsOfTraining {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Vilnius"))
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 19)))
        var years = try YearsOfTraining(person, answers: answers, seed: seed, calendar: calendar)
        try years.train(from: start, days: days)
        return years
    }

    @Test(arguments: InventedPerson.all, YearsOfTraining.Answers.allCases)
    func monthsOfTrainingStayInOrder(person: InventedPerson, answers: YearsOfTraining.Answers) throws {
        let months = try train(person, answers, seed: 1, days: Self.daysOfNormalRun)
        #expect(months.problems == [])
        #expect(months.plan.block >= 3 && Set(months.history.map(\.position)).count == months.history.count)
    }

    @Test func theSameSeedTrainsTheSameWay() throws {
        let person = try #require(InventedPerson.all.first)
        func history(_ seed: UInt64) throws -> [WorkoutLog] {
            try train(person, .acceptsEverything, seed: seed, days: Self.daysOfNormalRun).history
        }
        #expect(try history(1) == history(1))
        #expect(try history(1) != history(2))
    }

    @Test(.enabled(if: reportFolder != nil), arguments: runsOfReport)
    func fiveYearsWithReport(run: Run) throws {
        let (person, seed) = (run.person, run.seed)
        let folder = try #require(Self.reportFolder)
        let years = try train(person, run.answers, seed: seed, days: Self.daysOfReport)
        #expect(years.problems == [])
        let report = YearsReport(years, seed: seed), encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(report).write(to: folder.appending(path: "\(person.name)-\(run.answers.rawValue)-\(seed).json"))
        print(report.summary)
    }
}
