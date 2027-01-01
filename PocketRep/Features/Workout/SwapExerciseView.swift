import SwiftUI

/// Other exercises for the same muscle that suit the areas the user protects.
struct SwapExerciseView: View {
    let model: WorkoutViewModel
    @State private var question: SwapOption?
    @State private var search = ""
    /// Today only is the smaller step. The plan changes when the user says so.
    @State private var staysInPlan = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    private struct Group: Identifiable {
        let equipment: Equipment
        let options: [SwapOption]
        var id: Equipment { equipment }
    }

    var body: some View {
        NavigationStack {
            CardScreen {
                ChipGroup(
                    options: [false, true], title: { $0 ? .swapInPlan : .swapOnlyToday }, isSelected: { $0 == staysInPlan },
                    elementID: ElementID.swapScope, onTap: { staysInPlan = $0 })
                Note(text: staysInPlan ? .swapHelpInPlan : .swapHelpOnlyToday)
                ForEach(groups) { group in
                    Text(group.equipment.title).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader).padding(.top, Spacing.small)
                    ForEach(group.options) { option in
                        Button {
                            choose(option)
                        } label: {
                            Text(option.exercise.name).font(Typography.rowTitle).card()
                        }
                        .buttonStyle(.plain)
                        .elementID(.swapChoice(option.id))
                    }
                }
                if model.swapOptions.isEmpty {
                    if model.knowsSwapOptions { Note(text: .swapNone) }
                } else if groups.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
            .searchable(text: $search, prompt: Text(.swapSearch))
            .screenTitle(.swapTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }.elementID(.closeSwap)
                }
            }
            .alert(Text(questionText), isPresented: asks, presenting: question) { option in
                Button(.swapBarYes) { swap(to: option) }.elementID(.confirmSwap)
                Button(.swapBarNo, role: .cancel) {}.elementID(.declineSwap)
            }
        }
    }

    /// The options come with the most similar first. The group of the best one is on top.
    private var groups: [Group] {
        let found = model.swapOptions.filter {
            search.isEmpty || $0.exercise.name.string(in: locale).localizedStandardContains(search)
        }
        var order: [Equipment] = []
        for option in found where !order.contains(option.exercise.equipment) { order.append(option.exercise.equipment) }
        return order.map { equipment in Group(equipment: equipment, options: found.filter { $0.exercise.equipment == equipment }) }
    }

    private var questionText: LocalizedStringResource {
        let bar = LoadText.emptyBar(locale)
        guard let exercise = question?.exercise else { return .swapBarQuestion(bar: bar) }
        if exercise.isChoice(for: model.protectedAreas) {
            return .swapKneeQuestion(weight: LoadText(load: exercise.load, locale: locale).value(model.firstWeight(exercise)))
        }
        return exercise.load == .bodyweight ? .swapPullUpQuestion : .swapBarQuestion(bar: bar)
    }

    private var asks: Binding<Bool> {
        Binding {
            question != nil
        } set: {
            if !$0 { question = nil }
        }
    }

    private func choose(_ option: SwapOption) {
        if option.needsConfirmation { question = option } else { swap(to: option) }
    }

    private func swap(to option: SwapOption) {
        Task {
            await model.swap(to: option, staysInPlan: staysInPlan)
            dismiss()
        }
    }
}
