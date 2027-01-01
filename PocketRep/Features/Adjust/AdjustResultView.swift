import SwiftUI

/// Before and after, with a yes or a no.
struct AdjustResultView: View {
    let model: AdjustViewModel
    let option: AdjustOption
    let hurts: Bool
    let onClose: () -> Void

    var body: some View {
        let result = model.result(for: option)
        CardScreen {
            switch result {
            case .propose(let proposal):
                PlanChangeSummary(
                    changes: proposal.changes, before: proposal.before, after: proposal.after, catalog: model.catalog, next: proposal.next)
                ForEach(proposal.notes + (hurts && !proposal.notes.contains(.pain) ? [.pain] : []), id: \.self) { Note(text: $0.text) }
            case .say(let note):
                Text(note.text).font(Typography.rowTitle).card()
                if hurts, note != .pain { Note(text: .advicePain) }
            }
        }
        .bottomAction {
            switch result {
            case .propose(let proposal):
                Button(.changeApply) { Task { if await model.apply(option, proposal) { onClose() } } }.primaryActionStyle().disabled(
                    model.isSaving
                ).elementID(.applyChange)
                Button(.adviceCancel) { leave(.cancelled) }.secondaryActionStyle().solidCapsule().elementID(.cancelChange)
            case .say: Button(.adjustClose) { leave(.unchanged) }.primaryActionStyle().elementID(.closeAnswer)
            }
        }
        .screenTitle(option.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func leave(_ outcome: TrainingEvent.Outcome) {
        model.leave(option, outcome)
        onClose()
    }
}
