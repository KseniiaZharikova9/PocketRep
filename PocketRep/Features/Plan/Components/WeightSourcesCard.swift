import SwiftUI

/// Which first weights come from data, and which are the app's own judgement.
struct WeightSources {
    let derived: [Exercise]
    let judged: [Exercise]
    /// The dataset that asks to be credited.
    let credited: StartingWeightTable.Source
    let others: [URL]

    private static let creditedName = "fit20"

    init?(_ table: StartingWeightTable?, catalog: ExerciseCatalog) {
        guard let table, let credited = table.sources[Self.creditedName] else { return nil }
        let used = catalog.exercises.filter { $0.role != .archived && $0.usesWeight }
        derived = used.filter { table.row($0.id)?.basis == .derived }
        judged = used.filter { table.row($0.id)?.basis == .judgement }
        self.credited = credited
        others = table.sources.filter { $0.key != Self.creditedName }.map(\.value.link).sorted { $0.absoluteString < $1.absoluteString }
    }
}

struct WeightSourcesCard: View {
    let sources: WeightSources
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.weightSourcesTitle).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
            Text(.weightSourcesIntro).font(Typography.rowTitle)
            group(.weightSourcesDerived, sources.derived)
            group(.weightSourcesJudged, sources.judged)
            Text(.weightSourcesCredit(licence: sources.credited.licence)).font(Typography.caption).captionColor()
            SourceLinks(sources: [sources.credited.link] + sources.others)
        }
        .card()
    }

    private func group(_ title: LocalizedStringResource, _ exercises: [Exercise]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(title).font(Typography.rowTitle)
            Text(verbatim: exercises.map { $0.name.string(in: locale) }.formatted(.list(type: .and).locale(locale))).font(
                Typography.rowDetail
            ).captionColor()
        }
    }
}
