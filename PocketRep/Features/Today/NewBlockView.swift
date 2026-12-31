import SwiftUI

/// Once at the start of a block, and only when there is something to offer. One tap skips it.
struct NewBlockView: View {
    @State private var model: NewBlockViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    init(model: @autoclosure @escaping () -> NewBlockViewModel) { _model = State(initialValue: model()) }

    var body: some View {
        NavigationStack {
            CardScreen {
                if !model.improvements.isEmpty {
                    CardSection(title: .blockImproved) { ImprovementRows(improvements: model.improvements, catalog: model.catalog) }
                }
                switch model.offer {
                case .level(let level): LevelOfferCard(offer: level, answer: model.levelAnswer, onAnswer: model.answerLevel)
                case .changes(let offers):
                    ForEach(offers) { offer in
                        ExerciseOfferCard(offer: offer, catalog: model.catalog, answer: model.exerciseAnswers[offer.id]) {
                            model.answer(offer.id, accepts: $0)
                        }
                    }
                }
                WheelRow(title: .newBlockBodyWeight, values: UserProfile.weightChoices, selection: $model.bodyWeightKg) {
                    Units.kilograms($0, locale: locale)
                }
                .card()
                Note(text: .newBlockHelp)
            }
            .bottomAction {
                Button(.todayStartBlock(block: model.nextBlock)) { finish(model.start) }
                    .primaryActionStyle()
                    .disabled(model.isSaving)
                    .elementID(.startBlock)
            }
            .screenTitle(.newBlockTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.newBlockSkip) { finish(model.skip) }.disabled(model.isSaving).elementID(.skipOffers)
                }
            }
        }
    }

    private func finish(_ save: @escaping () async -> Bool) {
        Task { if await save() { dismiss() } }
    }
}
