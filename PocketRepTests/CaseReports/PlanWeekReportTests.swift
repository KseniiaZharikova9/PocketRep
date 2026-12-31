import Foundation
import Testing
@testable import PocketRep

/// The weeks this build makes for the reference cases, beside the reference and the fixed rotation, for a person to read.
struct PlanWeekReportTests {
    private struct Day: Encodable { let exercises: [Exercise.ID], leftOutForTime: [Exercise.ID] }
    private enum Difference: String, Encodable { case splitIsNotOffered, repeatedTooOften, order, time, gapWasFilled }
    private struct Case: Encodable {
        let id: Int, sex: String, age: Int, level: String, split: String, days: Int, limitations: [String], barTooHeavy: Bool
        /// In the order the model chose them.
        let chosen: [[Exercise.ID]]
        /// As the app shows them.
        let week: [Day]
        let reference: [[Exercise.ID]], rotation: [Day]
        let differencesFromReference: [Difference]
        /// How often the most repeated exercise comes in a week.
        let mostRepeats: [String: Int]
    }

    /// TEST_RUNNER_WEEKS_DIR=<folder>
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WEEKS_DIR"] != nil))
    func writeTheWeeks() async throws {
        let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["WEEKS_DIR"]))
        let model = await MovementModelAdapter.loaded()
        let cases = try PlanCase.all().enumerated().map { index, item in try report(index, item, model) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        try encoder.encode(cases).write(to: folder.appending(path: "plan-model-weeks.json"))
    }

    private func report(_ index: Int, _ item: PlanCase, _ model: MovementModelAdapter) throws -> Case {
        let rules = try item.rules(), profile = item.profile
        let chooser = ModelExerciseChooser(selector: rules.selector, scoring: model)
        let slots = WeekTemplate(for: profile, mostExercisesOfBeginners: rules.scheme.mostExercisesOfBeginners).days.map(\.muscles)
        let chosen = try chooser.exercises(for: slots, request: ExerciseRequest(profile: profile)).map { $0.map(\.id) }
        let week = days(try TrainingPlanBuilder(rules: rules, chooser: chooser).makeSchedule(for: profile))
        let rotation = days(try TrainingPlanBuilder(rules: rules).makeSchedule(for: profile))
        var differences: [Difference] = []
        if slots != item.slots {
            differences.append(.splitIsNotOffered)
        } else if chosen != item.week {
            differences.append(.repeatedTooOften)
        }
        let pairs = zip(chosen, week)
        if pairs.contains(where: { chosen, day in chosen.filter(day.exercises.contains) != day.exercises.filter(chosen.contains) }) {
            differences.append(.order)
        }
        if week.contains(where: { !$0.leftOutForTime.isEmpty }) { differences.append(.time) }
        if pairs.contains(where: { chosen, day in !Set(day.exercises).isSubset(of: chosen) }) { differences.append(.gapWasFilled) }
        return Case(
            id: index, sex: item.sex.rawValue, age: item.age, level: item.level, split: "\(profile.split)", days: item.days,
            limitations: item.limitations.map(\.rawValue).sorted(), barTooHeavy: item.barTooHeavy, chosen: chosen, week: week,
            reference: item.week, rotation: rotation, differencesFromReference: differences,
            mostRepeats: [
                "week": mostRepeats(week.map(\.exercises)), "reference": mostRepeats(item.week),
                "rotation": mostRepeats(rotation.map(\.exercises)),
            ])
    }

    private func days(_ schedule: WeekSchedule) -> [Day] {
        schedule.days.map { Day(exercises: $0.exercises.map(\.exerciseID), leftOutForTime: ($0.leftOutForTime ?? []).map(\.exerciseID)) }
    }

    private func mostRepeats(_ week: [[Exercise.ID]]) -> Int { Dictionary(grouping: week.joined()) { $0 }.values.map(\.count).max() ?? 0 }
}
