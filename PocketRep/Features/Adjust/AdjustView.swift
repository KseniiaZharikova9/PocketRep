import SwiftUI

/// Changes to the next workout or the plan, chosen from ready answers.
struct AdjustView: View {
    @State private var model: AdjustViewModel
    @State private var coordinator: AdjustCoordinator
    let onChangePlan: () -> Void
    @Environment(\.dismiss) private var dismiss

    init(
        model: @autoclosure @escaping () -> AdjustViewModel,
        coordinator: @autoclosure @escaping () -> AdjustCoordinator = AdjustCoordinator(), onChangePlan: @escaping () -> Void
    ) {
        _model = State(initialValue: model())
        _coordinator = State(initialValue: coordinator())
        self.onChangePlan = onChangePlan
    }

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            CardScreen {
                if model.hasNextWorkout { section(.adjustToday, AdjustTopic.today) }
                section(.adjustPlan, AdjustTopic.plan)
            }
            .screenTitle(.adjustTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { closeButton }
            .navigationDestination(for: AdjustRoute.self) { route in
                destination(route).toolbar {
                    // The answer has its own button to close, which also remembers what was decided.
                    if !route.isResult { closeButton }
                }
            }
        }
    }

    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(.guideClose, systemImage: Icon.close) { dismiss() }
        }
    }

    private func section(_ title: LocalizedStringResource, _ topics: [AdjustTopic]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(title).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
            ChoiceList(choices: topics, title: \.title, elementID: ElementID.adjustTopic) { topic in
                switch topic {
                case .tired: coordinator.open(.result(.tired, hurts: false))
                case .swap: coordinator.open(.exercises(hurts: false))
                case .week: onChangePlan()
                case .time, .sore, .ill, .hurts, .weight, .focus: coordinator.open(.topic(topic))
                }
            }
        }
    }

    @ViewBuilder private func destination(_ route: AdjustRoute) -> some View {
        switch route {
        case .topic(let topic): choices(topic)
        case .exercises(let hurts):
            list(hurts ? .adjustWhichHurts : .adjustWhichSwap, model.planned.map(\.id), title: name, elementID: ElementID.exerciseChoice) {
                .alternatives($0, hurts: hurts)
            }
        case .alternatives(let id, let hurts):
            let others = model.alternatives(to: id, hurts: hurts).map(\.id)
            if others.isEmpty {
                CardScreen {
                    Note(text: AdjustNote.noOtherExercise.text)
                    ChoiceList(choices: [AdjustOption.skip(id), .lighten(id)], title: \.title, elementID: \.elementID) {
                        coordinator.open(.result($0, hurts: hurts))
                    }
                    if hurts { Note(text: .advicePain) }
                }
                .screenTitle(name(id))
                .navigationBarTitleDisplayMode(.inline)
            } else {
                list(.adjustWhichNew, others, title: name, elementID: ElementID.exerciseChoice) {
                    .result(.swap(id, with: $0), hurts: hurts)
                }
            }
        case .result(let option, let hurts):
            AdjustResultView(model: model, option: option, hurts: hurts) { dismiss() }
        }
    }

    private func name(_ id: Exercise.ID) -> LocalizedStringResource { model.catalog[id]?.name ?? .adjustTopicSwap }

    @ViewBuilder private func choices(_ topic: AdjustTopic) -> some View {
        switch topic {
        case .time: list(topic.title, PlanConstants.timeLimitChoicesInMinutes.map { .shorter(minutes: $0) })
        case .sore: list(topic.title, BodyArea.allCases.map { .sore($0) })
        case .ill: list(topic.title, [.stillIll, .recovered])
        case .weight: list(topic.title, [.tooEasy, .tooHard])
        case .focus: list(topic.title, model.focusChoices.map { .focus($0) })
        case .hurts:
            CardScreen {
                ChoiceList(choices: Limitation.allCases, title: \.title, elementID: { .hurtingArea($0.rawValue) }) {
                    coordinator.open(.result(.hurts($0), hurts: true))
                }
                ChoiceList(choices: [true], title: { _ in .adjustHurtsExercise }, elementID: { _ in .oneExerciseHurts }) { _ in
                    coordinator.open(.exercises(hurts: true))
                }
                Note(text: .advicePain)
            }
            .screenTitle(topic.title)
            .navigationBarTitleDisplayMode(.inline)
        case .tired, .swap, .week: EmptyView()
        }
    }

    private func list(_ title: LocalizedStringResource, _ options: [AdjustOption]) -> some View {
        list(title, options, title: \.title, elementID: \.elementID) { .result($0, hurts: false) }
    }

    private func list<Choice: Hashable>(
        _ heading: LocalizedStringResource, _ choices: [Choice], title: @escaping (Choice) -> LocalizedStringResource,
        elementID: @escaping (Choice) -> ElementID, route: @escaping (Choice) -> AdjustRoute
    ) -> some View {
        CardScreen { ChoiceList(choices: choices, title: title, elementID: elementID) { coordinator.open(route($0)) } }
            .screenTitle(heading)
            .navigationBarTitleDisplayMode(.inline)
    }
}
