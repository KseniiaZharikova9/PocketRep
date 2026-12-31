import Foundation
import Testing
@testable import PocketRep

extension OneAtATime {
    @MainActor
    struct FirstWorkoutCaseTests {
        @Test func everyFirstWorkoutHasNumbersAndBothWalks() async throws {
            let cases = try await FirstWorkoutCases().all()
            #expect(cases.count == 24)
            for item in cases {
                for session in item.firstWeek {
                    #expect(session.walkBefore != nil && session.walkAfter != nil && !session.exercises.isEmpty)
                    #expect(session.exercises.allSatisfy { ($0.shownKg == nil) == ($0.load == LoadType.bodyweight.rawValue) }, "\(item.id)")
                }
            }
            // The heavier last set comes for everybody whose exercises went well, for beginners after their first weeks.
            // Where the weights come in big steps, one week is not enough for anybody.
            for item in cases {
                func rises(_ week: FirstWorkoutCases.LaterWeek) -> Bool {
                    week.sessions.contains { $0.exercises.contains { $0.mode == "\(SetMode.rising)" } }
                }
                // A week can go without it, because every exercise has a new weight at the same time.
                #expect(item.laterWeeks.suffix(2).contains(where: rises), "\(item.id)")
                #expect(item.person.level == "\(Experience.beginner)" || item.laterWeeks.dropFirst().allSatisfy(rises), "\(item.id)")
                for exercise in item.laterWeeks.flatMap(\.sessions).flatMap(\.exercises) {
                    #expect(exercise.sets == 3 && exercise.rows.count == 4, "\(item.id)")
                }
            }
            guard let folder = ProcessInfo.processInfo.environment["CASES_DIR"] else { return }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(cases).write(to: URL(filePath: folder).appending(path: "first-sessions.json"))
        }
    }
}
