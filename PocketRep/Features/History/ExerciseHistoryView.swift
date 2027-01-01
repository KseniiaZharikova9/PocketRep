import Charts
import SwiftUI

/// One line: the best set of every workout. The list under it has the same numbers in words.
struct ExerciseHistoryView: View {
    let history: ExerciseHistory
    @State private var chosenMachine: Int?
    @State private var selected: Date?
    @Environment(\.locale) private var locale

    private var machine: Int { chosenMachine ?? history.machines.first ?? 1 }
    private var results: [ExerciseHistory.Result] { history.results(machine: machine) }
    private var showsWeight: Bool { history.showsWeight(machine: machine) }
    /// A workout before the weight was entered has no place on a line of weights.
    private var points: [ExerciseHistory.Result] { showsWeight ? results.filter { $0.best.weightKg != nil } : results }

    private var dateDetail: ChartDateDetail {
        let dates = points.map(\.workout)
        return ChartDateDetail(from: dates.first ?? .now, to: dates.last ?? .now, calendar: .current)
    }

    var body: some View {
        CardScreen {
            Text(history.exercise.name).font(Typography.screenTitle).accessibilityAddTraits(.isHeader)
            if history.machines.count > 1 {
                ChipGroup(options: history.machines.sorted(), title: { .machineNumber(number: $0) }, isSelected: { $0 == machine }) {
                    chosenMachine = $0
                    selected = nil
                }
            }
            if let record = history.record(machine: machine), let last = results.last {
                ValuePair {
                    ValueWithCaption(value: text(record.best), caption: .historyBest)
                } second: {
                    ValueWithCaption(value: text(last.best), caption: .historyLatest)
                }
                .card()
            }
            CardSection(title: .historyChart) {
                if points.count > 1 {
                    Text(measure).font(Typography.rowDetail).captionColor()
                    chart
                } else {
                    Note(text: .historyOneResult)
                }
                if history.isHelp, showsWeight { Note(text: .historyChartHelp) }
            }
            CardSection(title: .historyAll) {
                ForEach(results.reversed()) { result in
                    LabeledContent {
                        Text(text(result.best)).monospacedDigit().foregroundStyle(Color.accentColor)
                    } label: {
                        Text(result.workout, format: .dateTime.day().month().year().locale(locale)).captionColor()
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var chart: some View {
        let picked = selected.flatMap { date in
            points.min { abs($0.workout.timeIntervalSince(date)) < abs($1.workout.timeIntervalSince(date)) }
        }
        return Chart(points) { result in
            LineMark(x: .value(Text(.historyDate), result.workout), y: .value(Text(.historyBest), value(result)))
                .lineStyle(StrokeStyle(lineWidth: Artwork.lineWidth, lineCap: .round, lineJoin: .round))
                .foregroundStyle(Color.accentColor)
            PointMark(x: .value(Text(.historyDate), result.workout), y: .value(Text(.historyBest), value(result)))
                .symbolSize(result == picked ? Artwork.selectedPointArea : Artwork.pointArea)
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel(Text(result.workout, format: .dateTime.day().month(.wide).locale(locale)))
                .accessibilityValue(Text(text(result.best)))
            if result == picked {
                RuleMark(x: .value(Text(.historyDate), result.workout))
                    .foregroundStyle(Palette.caption)
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        VStack(alignment: .leading) {
                            Text(text(result.best)).font(Typography.rowDetail.weight(.semibold).monospacedDigit())
                            Text(result.workout, format: dateDetail.formatOfOneDay.locale(locale)).font(Typography.caption).captionColor()
                        }
                        .padding(Spacing.small)
                        .background(Palette.control, in: .rect(cornerRadius: CornerRadius.tile))
                    }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            // Repetitions and seconds are whole, so a line between two of them would repeat a number.
            AxisMarks(values: showsWeight ? .automatic : .automatic(minimumStride: 1)) { mark in
                AxisGridLine().foregroundStyle(Palette.control)
                AxisValueLabel { if let value = mark.as(Double.self) { Text(axis(value)).captionColor() } }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: ChartLayout.numberOfDateLabels)) { _ in
                AxisValueLabel(format: dateDetail.format.locale(locale)).foregroundStyle(Palette.caption)
            }
        }
        .chartXSelection(value: $selected)
        .frame(height: Artwork.lineChartHeight)
        // Axis labels have little room. The list under the chart grows with the text.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var measure: LocalizedStringResource {
        if showsWeight { return LoadText.measure(history.exercise.load) }
        return history.exercise.isTimed ? .workoutTime : .workoutReps
    }

    private func value(_ result: ExerciseHistory.Result) -> Double { showsWeight ? result.best.weightKg ?? 0 : Double(result.best.count) }
    private func text(_ set: SetLog) -> String { SetText(history.exercise, locale: locale).line(set) }

    private func axis(_ value: Double) -> String {
        if showsWeight { return Units.weight(value, locale: locale) }
        return history.exercise.isTimed ? Units.seconds(Int(value), locale: locale) : Units.number(Int(value), locale: locale)
    }
}
