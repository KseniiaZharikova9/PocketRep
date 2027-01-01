import SwiftUI

/// Finished workouts by month, and the results of every exercise.
struct HistoryView: View {
    @Bindable var coordinator: HistoryCoordinator
    let store: TrainingStore
    let catalog: ExerciseCatalog
    let now: () -> Date
    @State private var month: Date?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            CardScreen {
                if store.workouts.isEmpty {
                    Note(text: .historyEmpty)
                } else {
                    // Seven columns do not fit the largest text. The list below says the same.
                    if dynamicTypeSize.isAccessibilitySize { header } else { calendarCard }
                    workouts
                    exercises
                }
            }
            .screenTitle(.tabHistory)
            .navigationDestination(for: HistoryRoute.self, destination: destination)
        }
    }

    @ViewBuilder private func destination(_ route: HistoryRoute) -> some View {
        switch route {
        case .workout(let id): FinishedWorkoutView(store: store, catalog: catalog, id: id)
        case .exercise(let id):
            if let history = catalog[id].flatMap({ ExerciseHistory($0, workouts: store.workouts) }) {
                ExerciseHistoryView(history: history)
            }
        }
    }

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.locale = locale
        return calendar
    }

    private var shown: Date { month ?? now() }
    private var grid: MonthGrid { MonthGrid(containing: shown, calendar: calendar) }
    private var monthly: [WorkoutLog] { store.workouts.filter { calendar.isDate($0.finishedAt, equalTo: shown, toGranularity: .month) } }

    // MARK: Month

    private var header: some View {
        HStack(spacing: Spacing.small) {
            Text(grid.start, format: .dateTime.month(.wide).year().locale(locale)).font(Typography.sectionTitle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            step(-1, .historyPreviousMonth, Icon.previous).elementID(.previousMonth)
            step(1, .historyNextMonth, Icon.opensDetail)
        }
    }

    private func step(_ months: Int, _ title: LocalizedStringResource, _ symbol: String) -> some View {
        Button {
            month = calendar.date(byAdding: .month, value: months, to: grid.start)
        } label: {
            Label(title, systemImage: symbol).labelStyle(.iconOnly).frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
                .contentShape(.rect)
        }
        .disabled(!canShow(months))
        .opacity(canShow(months) ? 1 : Opacity.unavailable)
    }

    /// From the month of the first workout to this month.
    private func canShow(_ months: Int) -> Bool {
        guard let target = calendar.date(byAdding: .month, value: months, to: grid.start), let first = store.workouts.last?.finishedAt
        else { return false }
        return calendar.compare(target, to: first, toGranularity: .month) != .orderedAscending
            && calendar.compare(target, to: now(), toGranularity: .month) != .orderedDescending
    }

    private var calendarCard: some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let grid = grid
        return VStack(spacing: Spacing.medium) {
            header
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: symbols.count), spacing: Spacing.xSmall) {
                ForEach(symbols.indices, id: \.self) { Text(symbols[($0 + first) % symbols.count]).font(Typography.caption).captionColor() }
                    .accessibilityHidden(true)
                ForEach(grid.days.indices, id: \.self) { index in
                    if let day = grid.days[index] { cell(day) } else { Color.clear.accessibilityHidden(true) }
                }
            }
        }
        .card()
    }

    @ViewBuilder private func cell(_ day: Date) -> some View {
        let number = Text(day, format: .dateTime.day().locale(locale)).font(Typography.rowDetail.monospacedDigit())
        if let workout = monthly.last(where: { calendar.isDate($0.finishedAt, inSameDayAs: day) }) {
            Button {
                coordinator.open(.workout(workout.id))
            } label: {
                number.fontWeight(.semibold)
                    .foregroundStyle(Palette.onAccent)
                    .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
                    .background { Circle().fill(Color.accentColor).padding(Spacing.xSmall) }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(day, format: .dateTime.day().month(.wide).locale(locale)))
            .accessibilityValue(Text(.historyTrained))
        } else {
            number.captionColor().frame(maxWidth: .infinity, minHeight: TouchTarget.minimum).accessibilityHidden(true)
        }
    }

    // MARK: Lists

    @ViewBuilder private var workouts: some View {
        if monthly.isEmpty {
            Note(text: .historyMonthEmpty)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(monthly) { workout in
                    if workout.id != monthly.first?.id { Divider() }
                    Button {
                        coordinator.open(.workout(workout.id))
                    } label: {
                        HistoryRow(
                            title: Text(workout.finishedAt, format: .dateTime.weekday(.wide).day().month(.wide).locale(locale)),
                            detail: Text(
                                .historySession(block: workout.position.block, week: workout.position.week, day: workout.position.day)))
                    }
                    .buttonStyle(.plain)
                    .elementID(.finishedWorkout)
                }
            }
            .padding(.vertical, -Spacing.small)
            .card()
        }
    }

    private var exercises: some View {
        CardSection(title: .historyExercises) {
            ForEach(ExerciseHistory.all(in: store.workouts, catalog: catalog)) { history in
                if let last = history.last {
                    Button {
                        coordinator.open(.exercise(history.id))
                    } label: {
                        HistoryRow(
                            title: Text(history.exercise.name), detail: Text(SetText(history.exercise, locale: locale).line(last.best)))
                    }
                    .buttonStyle(.plain)
                    .elementID(.exerciseHistory)
                }
            }
        }
    }
}
