import Foundation
import Observation

/// Answers that shape the plan. Nothing is saved before the user has seen what changes.
@MainActor
@Observable
final class PlanSettingsViewModel {
    var profile: UserProfile
    var birthYear: Int
    let catalog: ExerciseCatalog
    private(set) var isSaving = false
    private let store: TrainingStore
    private let now: () -> Date

    init(store: TrainingStore, catalog: ExerciseCatalog, now: @escaping () -> Date) {
        self.store = store
        self.catalog = catalog
        self.now = now
        profile = store.plan.profile
        birthYear = store.plan.birthYear(history: store.workouts, now: now())
    }

    var birthYears: [Int] { UserProfile.birthYearChoices(on: now()) }
    var plan: TrainingPlan { store.plan }

    var changes: [PlanChange] {
        let old = store.plan.profile
        var changes: [PlanChange] = []
        if profile.goal != old.goal { changes.append(.goal(profile.goal)) }
        if profile.experience != old.experience { changes.append(.experience(profile.experience)) }
        if profile.daysPerWeek != old.daysPerWeek { changes.append(.days(profile.daysPerWeek)) }
        if profile.split != old.split { changes.append(.split(profile.split)) }
        if profile.limitations != old.limitations { changes.append(.protected(profile.limitations)) }
        if birthYear != store.plan.birthYear(history: store.workouts, now: now()) { changes.append(.birthYear(birthYear)) }
        if profile.weightKg != old.weightKg { changes.append(.bodyWeight(profile.weightKg)) }
        return changes
    }

    var preview: TrainingPlan? { changes.isEmpty ? nil : store.preview(changes, on: now()) }

    func toggle(_ limitation: Limitation) { profile.limitations.formSymmetricDifference([limitation]) }

    /// - Returns: true when the new plan is saved.
    func apply() async -> Bool {
        guard !isSaving, let preview else { return false }
        isSaving = true
        defer { isSaving = false }
        return await store.apply(preview)
    }
}
