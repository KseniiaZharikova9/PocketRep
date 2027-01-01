import SwiftUI

/// The change made today, with a way back.
struct LastChangeNote: View {
    let store: TrainingStore
    let now: Date
    @Environment(\.locale) private var locale
    @Environment(\.exerciseCatalog) private var catalog

    static func isShown(_ store: TrainingStore, now: Date) -> Bool {
        store.canUndoChange && store.plan.changes.first.map { Calendar.current.isDate($0.date, inSameDayAs: now) } ?? false
    }

    var body: some View {
        if Self.isShown(store, now: now), let last = store.plan.changes.first {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    Text(.changeDone).font(Typography.caption).captionColor()
                    ForEach(last.changes, id: \.self) { Text($0.text(catalog: catalog, locale: locale)).font(Typography.rowTitle) }
                }
                .accessibilityElement(children: .combine)
                Button(.changeUndo) { Task { _ = await store.undoChange() } }.secondaryActionStyle().elementID(.undoChange)
            }
            .card()
        }
    }
}
