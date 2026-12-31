import Foundation
@testable import MovementRanking
import Testing
@testable import PocketRep

struct PlanPairTests {
    /// A stand-in for the published order, only to test the generator.
    private var standIn: ScoredOrdering { ScoredOrdering { Double($0.id.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 997 }) } }

    private func pairs() throws -> PlanPairs { PlanPairs(today: try .test(), new: try .test(ordering: standIn)) }

    /// How often published programmes used the movement.
    private static func published() throws -> PlanPairs {
        let ranker = try MovementRanker(), all = try ExerciseCatalog.test().exercises.map(\.id)
        let places = Dictionary(uniqueKeysWithValues: ranker.sortedByPopularity(all).enumerated().map { ($1, $0) })
        return PlanPairs(today: try .test(), new: try .test(ordering: ScoredOrdering { -Double(places[$0.id] ?? all.count) }))
    }

    /// Writes the files for the blind comparison: TEST_RUNNER_PAIRS_DIR=<folder>
    @Test(.enabled(if: ProcessInfo.processInfo.environment["PAIRS_DIR"] != nil))
    func writeThePairs() throws {
        let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["PAIRS_DIR"]))
        let result = try Self.published().make(60, seed: 20_261_230)
        try check(result)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        for (name, data) in [
            ("pairs", try encoder.encode(result.pairs)), ("pairs-key", try encoder.encode(result.key)),
            ("pairs-identical", try encoder.encode(result.identical)),
        ] {
            try data.write(to: folder.appending(path: name + ".json"), options: .withoutOverwriting)
        }
        let timed = result.pairs.count {
            zip($0.a, $0.b).contains { a, b in a.exercises.count { $0.unit == "seconds" } != b.exercises.count { $0.unit == "seconds" } }
        }
        print(
            "ORDER pairs \(result.pairs.count) identical \(result.identical.count) impossible \(result.impossible.count) hold against reps \(timed)"
        )
    }

    @Test func thePairsAreFairAndSpread() throws { try check(try pairs().make(60, seed: 1)) }

    private func check(_ result: PlanPairs.Result) throws {
        let catalog = try ExerciseCatalog.test()
        #expect(result.pairs.count == 60 && result.key.count == 60 && result.pairs.allSatisfy { $0.a != $0.b })
        #expect(result.key.count { $0.today == "a" } == 30)
        let people = result.pairs.map(\.profile)
        #expect(Dictionary(grouping: people, by: \.level).values.map(\.count) == [20, 20, 20])
        #expect(Dictionary(grouping: people, by: \.sex).values.map(\.count) == [30, 30])
        #expect(
            people.count { $0.age >= 65 } >= 20 && people.map(\.age).max() == 75
                && Set(people.map(\.minutesPerSession)) == [20, 30, 40, 50, 60])
        #expect(
            Set(people.map(\.daysPerWeek)).count == 4 && Set(people.map(\.split)).count == 2 && people.contains { !$0.protected.isEmpty })
        for pair in result.pairs {
            #expect(pair.a.count == pair.b.count)
            for (a, b) in zip(pair.a, pair.b) {
                #expect(
                    a.focus == b.focus && a.exercises.count == b.exercises.count,
                    "pair \(pair.id) \(pair.profile) \(a.exercises.map { ($0.exercise, $0.sets) }) \(b.exercises.map { ($0.exercise, $0.sets) })"
                )
                #expect(a.exercises.map(\.sets).reduce(0, +) == b.exercises.map(\.sets).reduce(0, +), "pair \(pair.id)")
                #expect(Set((a.exercises + b.exercises).filter { $0.unit == "reps" }.map { [$0.from, $0.to] }).count <= 1)
            }
            // Beginners start on machines, cables and light dumbbells on both sides.
            guard pair.profile.level == "beginner" else { continue }
            for item in (pair.a + pair.b).flatMap(\.exercises) { #expect(catalog[item.exercise]?.load != .barbell) }
        }
    }

    @Test func theSameOrderGivesOnlyIdenticalPairs() throws {
        let result = PlanPairs(today: try .test(), new: try .test()).make(6, seed: 2)
        #expect(result.pairs.isEmpty && !result.identical.isEmpty)
    }

    @Test func theSameSeedGivesTheSameFile() throws {
        func file() throws -> Data {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return try encoder.encode(try pairs().make(10, seed: 3).pairs)
        }
        #expect(try file() == file())
    }
}
