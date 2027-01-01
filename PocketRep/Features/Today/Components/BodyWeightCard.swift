import SwiftUI

/// After about half a year: is the body weight still right?
struct BodyWeightCard: View {
    let store: TrainingStore
    let now: Date
    @State private var isPicking = false
    @State private var weightKg = PersonalDataLimits.suggestedWeightInKg
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.bodyWeightQuestion(weight: Units.weight(store.plan.profile.weightKg, locale: locale))).font(Typography.rowTitle)
            ValuePair {
                Button(.bodyWeightSame) { Task { await store.confirmBodyWeight(on: now) } }
                    .secondaryActionStyle()
                    .elementID(.sameBodyWeight)
            } second: {
                Button(.bodyWeightUpdate) {
                    weightKg = store.plan.profile.weightKg
                    isPicking = true
                }
                .secondaryActionStyle()
                .elementID(.updateBodyWeight)
            }
        }
        .card()
        .sheet(isPresented: $isPicking, onDismiss: save) {
            WheelSheet(
                title: .newBlockBodyWeight, values: UserProfile.weightChoices(in: locale.weightUnit),
                selection: $weightKg.onWheel(in: locale.weightUnit)
            ) {
                Units.weight($0, locale: locale)
            }
        }
    }

    private func save() {
        guard weightKg != store.plan.profile.weightKg, let changed = store.preview([.bodyWeight(weightKg)], on: now) else { return }
        Task { _ = await store.apply(changed) }
    }
}
