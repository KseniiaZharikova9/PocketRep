import Foundation
import Observation

/// Answers that shape the plan. Nothing is saved before the user has seen what changes.
@MainActor
@Observable
final class PlanSettingsViewModel {
    var profile: UserProfile
    /// Today, which can be more than the age the plan was made for.
    var age: Int
    let catalog: ExerciseCatalog
    private(set) var isSaving = false
    /// Empty when the saved ones do not fit the number of workouts in the plan.
    private(set) var trainingDays: Set<Weekday>
    private var hasChosenDays = false
    private let store: TrainingStore
    private let reminders: ReminderService?
    private let now: () -> Date

    init(store: TrainingStore, catalog: ExerciseCatalog, reminders: ReminderService? = nil, now: @escaping () -> Date) {
        self.store = store
        self.catalog = catalog
        self.reminders = reminders
        let days = reminders?.settings.days ?? []
        trainingDays = days.count == store.plan.profile.daysPerWeek ? days : []
        self.now = now
        profile = store.plan.profile
        age = store.plan.age(history: store.workouts, now: now())
    }

    var plan: TrainingPlan { store.plan }

    var changes: [PlanChange] {
        let old = store.plan.profile
        var changes: [PlanChange] = []
        if profile.goal != old.goal { changes.append(.goal(profile.goal)) }
        if profile.experience != old.experience { changes.append(.experience(profile.experience)) }
        if profile.daysPerWeek != old.daysPerWeek { changes.append(.days(profile.daysPerWeek)) }
        if profile.split != old.split { changes.append(.split(profile.split)) }
        if profile.limitations != old.limitations { changes.append(.protected(profile.limitations)) }
        if age != store.plan.age(history: store.workouts, now: now()) { changes.append(.age(age)) }
        if profile.weightKg != old.weightKg { changes.append(.bodyWeight(profile.weightKg)) }
        return changes
    }

    var preview: TrainingPlan? { changes.isEmpty ? nil : store.preview(changes, on: now()) }

    var workoutsWithoutDays: Int? { trainingDays.isEmpty && !hasChosenDays ? plan.profile.daysPerWeek : nil }

    /// Other weekdays alone do not change the plan.
    var canApply: Bool {
        guard !isSaving, !hasChosenDays || trainingDays.trainingDaysProblem == nil else { return false }
        return changes.isEmpty ? hasChosenDays && trainingDays != reminders?.settings.days : preview != nil
    }

    /// The plan gets as many workouts as there are days.
    func toggle(_ day: Weekday) {
        trainingDays.formSymmetricDifference([day])
        hasChosenDays = true
        profile.daysPerWeek = trainingDays.trainingDaysProblem == nil ? trainingDays.count : plan.profile.daysPerWeek
    }

    func toggle(_ limitation: Limitation) { profile.limitations.formSymmetricDifference([limitation]) }

    /// - Returns: true when everything is saved.
    func apply() async -> Bool {
        guard canApply else { return false }
        isSaving = true
        defer { isSaving = false }
        if let preview, !(await store.apply(preview)) { return false }
        if hasChosenDays { reminders?.choose(trainingDays) }
        return true
    }
}
