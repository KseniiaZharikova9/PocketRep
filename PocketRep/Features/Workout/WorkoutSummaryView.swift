import SwiftUI

struct WorkoutSummaryView: View {
    let model: WorkoutSummaryViewModel
    let onDone: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        CardScreen {
            Text(.summaryTitle).font(Typography.hero).accessibilityAddTraits(.isHeader)
                .padding(.vertical, Spacing.medium)
            facts.card(.focus)
            CardSection(title: .summaryEffort) {
                ChipGroup(
                    options: Effort.allCases, title: \.title, isSelected: { model.effort == $0 },
                    onTap: { effort in Task { await model.rate(effort) } })
                Note(text: .summaryEffortHelp)
            }
            CardSection(title: .summaryImproved) {
                if model.improvements.isEmpty {
                    Note(text: model.summary.hasComparison ? .summaryNothingImproved : .summaryFirstResults)
                }
                ImprovementRows(improvements: model.summary.improvements, catalog: model.catalog)
            }
            CardSection(title: .summaryNext) { Text(next).font(Typography.rowTitle) }
            ExpandableCard(title: .summaryDetails, elementID: .summaryDetails) { details }
        }
        .bottomAction {
            Button(.summaryDone, action: onDone).primaryActionStyle().elementID(.closeSummary)
        }
    }

    /// Every set as it was done.
    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            ForEach(model.summary.exercises, id: \.exerciseID) { item in
                if let exercise = model.catalog[item.exerciseID] {
                    VStack(alignment: .leading, spacing: Spacing.small) {
                        Text(exercise.name).font(Typography.rowTitle.weight(.semibold))
                        DoneSetList(sets: item.sets, exercise: exercise)
                    }
                }
            }
            ForEach(model.walks, id: \.place) { state in
                if state.outcome == .done { WalkLine(place: state.place, walk: state.walk) } else { Note(text: state.place.skipped) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var facts: some View {
        let sets = ValueWithCaption(
            value: Units.number(model.summary.setCount, locale: locale), caption: .summarySets, font: Typography.mainValue)
        if let minutes = model.summary.minutes {
            ValuePair {
                sets
            } second: {
                ValueWithCaption(value: Units.minutes(minutes, locale: locale), caption: .summaryTime, font: Typography.mainValue)
            }
        } else {
            sets
        }
    }

    private var next: LocalizedStringResource {
        switch model.next {
        case .workout(let day): .summaryNextSession(day: day.id, focus: day.focus.title.string(in: locale))
        case .newWeek(let week, let day):
            .summaryNextWeek(finished: week - 1, week: week, day: day.id, focus: day.focus.title.string(in: locale))
        case .blockDone: .summaryNextBlock
        }
    }
}
