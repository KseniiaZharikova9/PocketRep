import Foundation

extension TrainingSplit {
    var title: LocalizedStringResource {
        switch self {
        case .fullBody: .splitFullBody
        case .upperLower: .splitUpperLower
        }
    }
}

extension PlanChange {
    /// Why the plan looks different after it. Changes of the next workout say it themselves.
    func reason(from before: TrainingPlan, to after: TrainingPlan, catalog: ExerciseCatalog) -> LocalizedStringResource? {
        switch self {
        case .hurts: .changeWhyHurts
        case .protected(let areas): areas.isEmpty ? nil : .changeWhyProtected
        case .emphasize: .changeWhyEmphasize
        case .days: work(from: before, to: after, catalog: catalog)
        // A new number of days says it already.
        case .split: before.profile.daysPerWeek == after.profile.daysPerWeek ? work(from: before, to: after, catalog: catalog) : nil
        case .goal: .changeWhyGoal
        case .experience: .changeWhyExperience
        case .leaveOut, .include, .replace, .adjust, .newPlan, .lighterStart, .age, .birthYear, .bodyWeight: nil
        }
    }

    /// Worked out from the two plans, so it is never a promise the plan does not keep.
    private func work(from before: TrainingPlan, to after: TrainingPlan, catalog: ExerciseCatalog) -> LocalizedStringResource {
        let old = WeeklyMuscleCoverage(before.schedule, catalog: catalog), new = WeeklyMuscleCoverage(after.schedule, catalog: catalog)
        let isDays = if case .days = self { true } else { false }
        let days = isDays ? after.schedule.days.count - before.schedule.days.count : 0
        return switch new.work(comparedWith: old) {
        case .same: isDays ? .changeWhyDays : .changeWhySplit
        case .less: days < 0 ? .changeFewerDaysLess(before: old.sets, after: new.sets) : .changeLessWork(before: old.sets, after: new.sets)
        case .more: days > 0 ? .changeMoreDaysMore(before: old.sets, after: new.sets) : .changeMoreWork(before: old.sets, after: new.sets)
        }
    }

    /// Whether the week is laid out anew, so the user wants to know how often a muscle comes.
    private var dividesWeek: Bool {
        switch self {
        case .days, .split: true
        default: false
        }
    }

    /// How often the main muscles come in the new week. Empty for changes that keep the week.
    static func coverage(of changes: [PlanChange], in schedule: WeekSchedule, catalog: ExerciseCatalog, locale: Locale) -> [String] {
        guard changes.contains(where: \.dividesWeek) else { return [] }
        let week = WeeklyMuscleCoverage(schedule, catalog: catalog)
        func names(_ muscles: [CoveredMuscle]) -> String {
            muscles.map { $0.title.string(in: locale) }.formatted(.list(type: .and).locale(locale))
        }
        var lines: [LocalizedStringResource] = []
        if !week.once.isEmpty { lines.append(.changeMusclesOnce(muscles: names(week.once))) }
        if !week.never.isEmpty { lines.append(.changeMusclesNever(muscles: names(week.never))) }
        return (lines.isEmpty ? [.changeMusclesTwice] : lines).map { $0.string(in: locale) }
    }

    /// One line for the change, such as "Days per week: 4".
    func text(catalog: ExerciseCatalog, locale: Locale) -> String {
        func name(_ id: Exercise.ID) -> String { catalog[id]?.name.string(in: locale) ?? id }
        let text: LocalizedStringResource =
            switch self {
            case .goal(let goal): .changeGoal(value: goal.title.string(in: locale))
            case .experience(let experience): .changeExperience(value: experience.title.string(in: locale))
            case .days(let days): .changeDays(days: days)
            case .split(let split): .changeSplit(value: split.title.string(in: locale))
            case .protected(let areas):
                areas.isEmpty
                    ? .changeProtectedNone
                    : .changeProtected(
                        value: Limitation.allCases.filter(areas.contains).map { $0.title.string(in: locale) }.formatted(
                            .list(type: .and).locale(locale)))
            case .hurts(let area): .changeProtected(value: area.title.string(in: locale))
            case .leaveOut(let id): .changeLeaveOut(exercise: name(id))
            case .include(let id): .changeInclude(exercise: name(id))
            case .emphasize(let muscle): .changeEmphasize(muscle: muscle.title.string(in: locale))
            case .newPlan: .changeNewPlan
            case .lighterStart(let id, let weight):
                .changeLighterStart(
                    exercise: name(id), weight: catalog[id].map { SetText($0, locale: locale).weight(weight) } ?? "")
            case .age(let years): .changeAge(age: Units.number(years, locale: locale))
            case .birthYear: .changeAgeCorrected
            case .bodyWeight(let weight): .changeBodyWeight(weight: Units.kilograms(weight, locale: locale))
            case .adjust(let kind):
                switch kind {
                case .mildCold: .adjustMildCold
                case .afterIllness: .adjustAfterIllness
                case .tired: .adjustTired
                case .heavier: .adjustHeavier
                case .lighter: .adjustLighter
                case .sore(.legs): .adjustSoreLegs
                case .sore(.upperBody): .adjustSoreUpperBody
                case .shorter(let minutes): .adjustShorter(duration: Units.minutes(minutes, locale: locale))
                case .skip(let id): .adjustSkip(exercise: name(id))
                case .lighten(let id): .adjustLighten(exercise: name(id))
                }
            case .replace(let old, let new): .changeReplace(old: name(old), new: name(new))
            }
        return text.string(in: locale)
    }
}

extension CoveredMuscle {
    var title: LocalizedStringResource {
        switch self {
        case .quads: MuscleGroup.quads.title
        case .hamstrings: .muscleHamstrings
        case .glutes: .muscleGlutes
        case .chest: MuscleGroup.chest.title
        case .back: MuscleGroup.back.title
        case .shoulders: MuscleGroup.shoulders.title
        case .core: MuscleGroup.core.title
        }
    }
}
