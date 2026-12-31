import SwiftUI

/// What a change does, before it is applied.
struct PlanChangeSummary: View {
    let changes: [PlanChange]
    let before: TrainingPlan
    let after: TrainingPlan
    let catalog: ExerciseCatalog
    var next: PlanProposal.Comparison?
    @Environment(\.locale) private var locale

    var body: some View {
        CardSection(title: .changeTitle) {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                ForEach(changes, id: \.self) { change in
                    VStack(alignment: .leading, spacing: Spacing.xSmall) {
                        Text(change.text(catalog: catalog, locale: locale)).fontWeight(.semibold)
                        if let reason = change.reason(from: before, to: after, catalog: catalog) { Text(reason) }
                    }
                    .accessibilityElement(children: .combine)
                }
                ForEach(PlanChange.coverage(of: changes, in: after.schedule, catalog: catalog, locale: locale), id: \.self) { Text($0) }
                if let next {
                    if (next.before.minutes, next.before.sets) != (next.after.minutes, next.after.sets) {
                        VStack(alignment: .leading, spacing: Spacing.xSmall) {
                            Text(.changeNextSession).captionColor()
                            Text(.changeSessionFacts(before: text(next.before), after: text(next.after)))
                        }
                        .accessibilityElement(children: .combine)
                    }
                    targets(next)
                }
                if after.block == before.block { weeklySets }
                names(.changeAdded, in: after, without: before)
                names(.changeRemoved, in: before, without: after)
                if after.block != before.block { Text(.changeNewBlock).captionColor() } else { Text(.changeRestStays).captionColor() }
            }
            .font(Typography.rowDetail)
        }
    }

    /// Only what is different. The first ones are enough to see the size of the step.
    @ViewBuilder private func targets(_ next: PlanProposal.Comparison) -> some View {
        let changed = next.after.exercises.filter { id in next.before.targets[id].map { $0 != next.after.targets[id] } ?? false }
        ForEach(changed.prefix(PlanConstants.numberOfWeightChangesToShow), id: \.self) { id in
            if let exercise = catalog[id], let before = next.before.targets[id], let after = next.after.targets[id] {
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    Text(exercise.name).captionColor()
                    Text(
                        .changeSessionFacts(
                            before: SetText(exercise, locale: locale).line(before), after: SetText(exercise, locale: locale).line(after)))
                }
                .accessibilityElement(children: .combine)
            }
        }
        let left = next.before.exercises.filter { !next.after.exercises.contains($0) }.compactMap { catalog[$0]?.name.string(in: locale) }
        if !left.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(.changeSkippedNext).captionColor()
                Text(left.formatted(.list(type: .and).locale(locale)))
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// Only the muscles that get more or less than before.
    @ViewBuilder private var weeklySets: some View {
        let changed = MuscleGroup.allCases.map {
            ($0, before.schedule.weeklySets(for: $0, in: catalog), after.schedule.weeklySets(for: $0, in: catalog))
        }.filter { $0.1 != $0.2 }
        if !changed.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(.changeWeeklySets).captionColor()
                ForEach(changed, id: \.0) { muscle, old, new in
                    Text(.changeMuscleSets(muscle: muscle.title.string(in: locale), before: old, after: new))
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func text(_ facts: WorkoutFacts) -> String {
        [Units.minutes(facts.minutes, locale: locale), LocalizedStringResource.changeSets(sets: facts.sets).string(in: locale)].joined(
            separator: ", ")
    }

    @ViewBuilder private func names(_ title: LocalizedStringResource, in plan: TrainingPlan, without other: TrainingPlan) -> some View {
        let old = Set(other.schedule.days.flatMap(\.exercises).map(\.exerciseID))
        let ids = Set(plan.schedule.days.flatMap(\.exercises).map(\.exerciseID)).subtracting(old)
        if !ids.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(title).captionColor()
                Text(
                    catalog.exercises.filter { ids.contains($0.id) }.map { $0.name.string(in: locale) }.formatted(
                        .list(type: .and).locale(locale)))
            }
            .accessibilityElement(children: .combine)
        }
    }
}
