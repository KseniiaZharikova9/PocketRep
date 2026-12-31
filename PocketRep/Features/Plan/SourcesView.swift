import SwiftUI

/// What the plan is based on, and how sure that is.
struct SourcesView: View {
    @Environment(\.ruleBook) private var book
    @Environment(\.weightSources) private var weights
    @Environment(\.setSources) private var setSources

    var body: some View {
        CardScreen {
            Text(.sourcesNotReviewed).font(Typography.rowTitle).card()
            Note(text: .safetyAskDoctor)
            Text(.sourcesExerciseChoice).font(Typography.rowTitle).card()
            if let setSources {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    Text(.sourcesSetsTitle).font(Typography.cardTitle).accessibilityAddTraits(.isHeader)
                    Text(.sourcesSetsIntro).font(Typography.rowTitle)
                    SourceLinks(sources: setSources)
                }
                .card()
            }
            if let weights { WeightSourcesCard(sources: weights) }
            ForEach(RuleID.allCases, id: \.self) { id in
                if let rule = book?[id] {
                    VStack(alignment: .leading, spacing: Spacing.small) {
                        Text(id.reason).font(Typography.rowTitle)
                        Text(rule.evidence.title).font(Typography.caption).captionColor()
                        SourceLinks(sources: rule.sources)
                    }
                    .card()
                }
            }
        }
        .screenTitle(.sourcesTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension EnvironmentValues {
    @Entry var ruleBook: TrainingRuleBook?
    @Entry var weightSources: WeightSources?
    /// Studies behind the scheme of sets.
    @Entry var setSources: [URL]?
}
