import SwiftUI

/// What was changed and when, with a way back for the newest change.
struct PlanChangeList: View {
    let store: TrainingStore
    @Environment(\.locale) private var locale
    @Environment(\.exerciseCatalog) private var catalog

    var body: some View {
        let lines = lines
        if !lines.isEmpty {
            CardSection(title: .changeLogTitle) {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    ForEach(lines) { entry in
                        VStack(alignment: .leading, spacing: Spacing.xSmall) {
                            Text(entry.date, format: .dateTime.day().month(.wide)).captionColor()
                            ForEach(entry.texts, id: \.self) { Text($0) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if store.canUndoChange {
                        Button(.changeUndo) { Task { _ = await store.undoChange() } }.secondaryActionStyle().elementID(.undoChange)
                    }
                }
                .font(Typography.rowDetail)
            }
        }
    }

    private struct Line: Identifiable {
        let id: String
        let date: Date
        let texts: [String]
    }

    /// Newest first.
    private var lines: [Line] {
        let lines = store.plan.changes.map { entry in
            Line(id: entry.id.uuidString, date: entry.date, texts: entry.changes.map { $0.text(catalog: catalog, locale: locale) })
        }
        return Array(lines.sorted { $0.date > $1.date }.prefix(PlanConstants.numberOfPlanChangesToShow))
    }
}
