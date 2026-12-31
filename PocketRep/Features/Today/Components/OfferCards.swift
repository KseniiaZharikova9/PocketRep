import SwiftUI

struct LevelOfferCard: View {
    let offer: NewBlockOffer.LevelOffer
    let answer: Bool?
    let onAnswer: (Bool) -> Void

    var body: some View {
        CardSection(title: .newBlockLevelTitle) {
            Text(offer.question).font(Typography.rowDetail)
            AcceptOrKeep(answer: answer, keep: .newBlockLevelNotYet, elementID: ElementID.levelAnswer, onAnswer: onAnswer)
        }
    }
}

/// One change of the plan with its reason.
struct ExerciseOfferCard: View {
    let offer: NewBlockOffer.ExerciseOffer
    let catalog: ExerciseCatalog
    let answer: Bool?
    let onAnswer: (Bool) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(offer.change.text(catalog: catalog, locale: locale)).font(Typography.sectionTitle)
                Text(offer.reason.text).font(Typography.rowDetail)
                if offer.isHarder { Text(.newBlockHarder).font(Typography.rowDetail) }
            }
            .accessibilityElement(children: .combine)
            AcceptOrKeep(
                answer: answer, keep: .newBlockKeep, elementID: { .offerAnswer(offer.exercise, accepts: $0) }, onAnswer: onAnswer)
        }
        .card()
    }
}

/// Nothing is chosen at first, and nothing changes without an answer.
private struct AcceptOrKeep: View {
    let answer: Bool?
    let keep: LocalizedStringResource
    let elementID: (Bool) -> ElementID
    let onAnswer: (Bool) -> Void

    var body: some View {
        ChipGroup(
            options: [true, false], title: { $0 ? .newBlockAccept : keep }, isSelected: { answer == $0 }, elementID: elementID,
            onTap: onAnswer)
    }
}
