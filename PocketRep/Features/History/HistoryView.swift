import SwiftUI

/// Finished workouts by month, and the results of every exercise.
struct HistoryView: View {
    @Bindable var coordinator: HistoryCoordinator
    let now: () -> Date
    @State private var model: HistoryViewModel
    @State private var chosenMonth: Date?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(coordinator: HistoryCoordinator, store: TrainingStore, catalog: ExerciseCatalog, now: @escaping () -> Date) {
        self.coordinator = coordinator
        self.now = now
        _model = State(initialValue: HistoryViewModel(store: store, catalog: catalog))
    }

    private var store: TrainingStore { model.store }
    private var catalog: ExerciseCatalog { model.catalog }

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            CardScreen {
                if store.workouts.isEmpty {
                    Note(text: .historyEmpty)
                } else {
                    let month = HistoryMonth(containing: chosenMonth ?? now(), log: store.workouts, calendar: calendar)
                    // Seven columns do not fit the largest text. The list below says the same.
                    if dynamicTypeSize.isAccessibilitySize { header(month.grid) } else { calendarCard(month) }
                    workouts(of: month)
                    if !model.exercises.isEmpty { exercises }
                }
            }
            .screenTitle(.tabHistory)
            .navigationDestination(for: HistoryRoute.self, destination: destination)
        }
        .task(id: store.workouts) { await model.updateExercises() }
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

    /// The longest names of days do not fit into a line of the largest text.
    private var weekday: Date.FormatStyle.Symbol.Weekday { dynamicTypeSize.isAccessibilitySize ? .abbreviated : .wide }
    private var calendar: Calendar { .current(in: locale) }

    // MARK: Month

    private func header(_ grid: MonthGrid) -> some View {
        HStack(spacing: Spacing.small) {
            Text(grid.start, format: .dateTime.month(.wide).year().locale(locale)).font(Typography.sectionTitle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            step(-1, from: grid.start, .historyPreviousMonth, Icon.previous).elementID(.previousMonth)
            step(1, from: grid.start, .historyNextMonth, Icon.opensDetail)
        }
    }

    private func step(_ months: Int, from start: Date, _ title: LocalizedStringResource, _ symbol: String) -> some View {
        let isPossible = canShow(months, from: start)
        return Button {
            chosenMonth = calendar.date(byAdding: .month, value: months, to: start)
        } label: {
            Label(title, systemImage: symbol).labelStyle(.iconOnly).frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
                .contentShape(.rect)
        }
        .disabled(!isPossible)
        .opacity(isPossible ? 1 : Opacity.unavailable)
    }

    /// From the month of the first workout to this month.
    private func canShow(_ months: Int, from start: Date) -> Bool {
        guard let target = calendar.date(byAdding: .month, value: months, to: start), let first = store.workouts.last?.finishedAt
        else { return false }
        return calendar.compare(target, to: first, toGranularity: .month) != .orderedAscending
            && calendar.compare(target, to: now(), toGranularity: .month) != .orderedDescending
    }

    private func calendarCard(_ month: HistoryMonth) -> some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let grid = month.grid
        return VStack(spacing: Spacing.medium) {
            header(grid)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: symbols.count), spacing: Spacing.xSmall) {
                ForEach(symbols.indices, id: \.self) { Text(symbols[($0 + first) % symbols.count]).font(Typography.caption).captionColor() }
                    .accessibilityHidden(true)
                ForEach(grid.days.indices, id: \.self) { index in
                    if let day = grid.days[index] {
                        cell(day, workout: month.workout(on: day))
                    } else {
                        Color.clear.accessibilityHidden(true)
                    }
                }
            }
        }
        .card()
    }

    @ViewBuilder private func cell(_ day: Date, workout: WorkoutLog?) -> some View {
        let number = Text(day, format: .dateTime.day().locale(locale)).font(Typography.rowDetail.monospacedDigit())
        if let workout {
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

    @ViewBuilder private func workouts(of month: HistoryMonth) -> some View {
        if month.workouts.isEmpty {
            Note(text: .historyMonthEmpty)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(month.workouts) { workout in
                    if workout.id != month.workouts.first?.id { Divider() }
                    Button {
                        coordinator.open(.workout(workout.id))
                    } label: {
                        HistoryRow(
                            title: Text(workout.finishedAt, format: .dateTime.weekday(weekday).day().month(.wide).locale(locale)),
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
            ForEach(model.exercises) { history in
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
