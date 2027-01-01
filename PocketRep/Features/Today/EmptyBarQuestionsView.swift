import SwiftUI

struct EmptyBarQuestionsView: View {
    let checks: [EmptyBarQuestion]
    let onSave: ([Exercise.ID: Bool]) async -> Void
    /// Whatever is not chosen counts as a no, which is the safe answer.
    @State private var confirmed: Set<Exercise.ID> = []
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CardScreen {
                Text(.barCheckQuestion(bar: LoadText.emptyBar(locale))).font(Typography.cardTitle)
                Note(text: .barCheckHelp)
                ForEach(checks) { check in
                    Toggle(isOn: isConfirmed(check.id)) { Text(check.exercise.name).font(Typography.rowTitle) }
                        .tint(Palette.switchOn)
                        .card()
                }
            }
            .bottomAction {
                Button(.barCheckSave, action: save).primaryActionStyle()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }
                }
            }
        }
    }

    private func save() {
        let answers = Dictionary(uniqueKeysWithValues: checks.map { ($0.id, confirmed.contains($0.id)) })
        Task {
            await onSave(answers)
            dismiss()
        }
    }

    private func isConfirmed(_ id: Exercise.ID) -> Binding<Bool> {
        Binding {
            confirmed.contains(id)
        } set: {
            if $0 { confirmed.insert(id) } else { confirmed.remove(id) }
        }
    }
}
