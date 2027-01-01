import SwiftUI

/// Says what the answers led to, before the first workout.
struct PlanReadyView: View {
    let plan: TrainingPlan
    let isSaving: Bool
    let onBack: () -> Void
    let onStart: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            CardScreen {
                Text(.planReadyTitle).font(Typography.hero).accessibilityAddTraits(.isHeader).padding(.vertical, Spacing.medium)
                VStack(alignment: .leading, spacing: Spacing.large) {
                    fact(Icon.plan, .planReadyDays(days: plan.profile.daysPerWeek, split: plan.profile.split.title.string(in: locale)))
                    fact(Icon.barbell, equipment)
                    fact(Icon.protected, protected)
                }
                .card()
                if dynamicTypeSize.isAccessibilitySize { action }
            }
            .bottomAction {
                if !dynamicTypeSize.isAccessibilitySize { action }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.navigationBack, systemImage: Icon.previous, action: onBack).disabled(isSaving)
                }
            }
        }
    }

    private var action: some View {
        Button(.planReadyStart, action: onStart).primaryActionStyle().disabled(isSaving).elementID(.toFirstWorkout)
    }

    private func fact(_ symbol: String, _ text: LocalizedStringResource) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.medium) {
            Image(systemName: symbol).guideColor().accessibilityHidden(true)
            Text(text).font(Typography.rowTitle)
        }
    }

    private var equipment: LocalizedStringResource {
        plan.profile.experience == .beginner ? .planReadyEquipmentBeginner : .planReadyEquipment
    }

    private var protected: LocalizedStringResource {
        let areas = Limitation.allCases.filter(plan.profile.limitations.contains).map { $0.title.string(in: locale) }
        return areas.isEmpty ? .planReadyNothingProtected : .planReadyProtected(areas: areas.formatted(.list(type: .and).locale(locale)))
    }
}
