import SwiftUI

/// How to do the exercise, out of the way until it is needed.
struct TechniqueView: View {
    let exercise: Exercise
    /// Lessons the user has already seen.
    let tips: [Tip]
    /// Once the cue is no longer under the clip.
    var showsCue = false
    @Environment(\.locale) private var locale
    @Environment(\.protectedAreas) private var protectedAreas
    @State var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                if showsCue, let cue = exercise.cue(for: protectedAreas) { Text(cue).fontWeight(.semibold) }
                if let technique = exercise.technique { guide(technique) }
                Text(.guideSafety).captionColor()
                ForEach(tips, id: \.self) { TipText(tip: $0) }
            }
            .font(Typography.rowDetail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.medium)
        } label: {
            Text(.guideTechnique).font(Typography.sectionTitle).multilineTextAlignment(.leading).frame(minHeight: TouchTarget.minimum)
        }
        .padding(.vertical, -Spacing.medium)
        .card()
    }

    @ViewBuilder private func guide(_ technique: Technique) -> some View {
        ForEach(Array(exercise.steps(for: protectedAreas).enumerated()), id: \.offset) { index, step in
            HStack(alignment: .firstTextBaseline, spacing: Spacing.small) {
                Text(verbatim: Units.number(index + 1, locale: locale)).font(Typography.rowTitle.monospacedDigit())
                Text(step)
            }
            .accessibilityElement(children: .combine)
        }
        if exercise.load.rules.isMachine { Text(.guideMachine) }
        labeled(.guideMistake, exercise.commonMistake)
        labeled(.guideStop, exercise.stopWhen)
        let care = exercise.needsCare(for: protectedAreas) ? exercise.care : nil
        if care != nil { Text(.guideCareNotReviewed) }
        SourceLinks(sources: technique.sources + (care?.sources ?? []))
    }

    private func labeled(_ title: LocalizedStringResource, _ text: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            Text(title).fontWeight(.semibold)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }
}
