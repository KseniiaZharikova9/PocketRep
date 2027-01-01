import Foundation
import Testing
@testable import PocketRep

@MainActor
struct ReminderTests {
    private final class FakeReminderStore: ReminderStoring {
        private(set) var saved: TrainingReminder?
        func load() -> TrainingReminder? { saved }
        func save(_ reminder: TrainingReminder) { saved = reminder }
    }

    private final class FakeReminderAlerts: ReminderAlerting {
        var allows = true
        private(set) var scheduled: [(reminder: TrainingReminder, title: String)] = []
        func ask() async -> Bool { allows }
        func schedule(_ reminder: TrainingReminder, title: String, body: String) async { scheduled.append((reminder, title)) }
    }

    private let store = FakeReminderStore(), alerts = FakeReminderAlerts(), language = LanguageService.test()
    private var service: ReminderService { ReminderService(store: store, alerts: alerts, language: language) }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    @Test func daysAloneRemindOfNothing() async {
        let service = service
        service.toggle(.monday)
        service.toggle(.friday)
        service.toggle(.friday)
        await service.finishUpdating()
        #expect(store.saved?.days == [.monday] && store.saved?.isOn == false && alerts.scheduled.isEmpty)
    }

    @Test func oneReminderFollowsTheDaysAndTheTime() async {
        let service = service
        service.toggle(.monday)
        await service.setOn(true)
        service.setTime(hour: 7, minute: 30)
        await service.finishUpdating()
        #expect(alerts.scheduled.last?.reminder == TrainingReminder(days: [.monday], isOn: true, hour: 7, minute: 30))
        let title = alerts.scheduled.last?.title
        language.select(.russian)
        service.languageChanged()
        await service.setOn(false)
        await service.finishUpdating()
        #expect(alerts.scheduled.dropLast().last?.title != title && alerts.scheduled.last?.reminder.isOn == false)
        #expect(ReminderService(store: store, alerts: alerts, language: language).settings == service.settings)
    }

    @Test func withoutPermissionTheSwitchStaysOff() async {
        let service = service
        alerts.allows = false
        service.toggle(.monday)
        await service.setOn(true)
        #expect(service.isRefused && !service.settings.isOn && alerts.scheduled.isEmpty)
    }

    /// 1 January 1970 was a Thursday.
    @Test func theNextDayIsTodayUntilTheWorkoutIsDone() {
        let thursday = Date(timeIntervalSince1970: 0)
        var reminder = TrainingReminder(days: [.monday, .thursday])
        #expect(reminder.nextDay(from: thursday, hasTrainedToday: false, calendar: calendar) == .thursday)
        #expect(reminder.nextDay(from: thursday, hasTrainedToday: true, calendar: calendar) == .monday)
        reminder.days = [.thursday]
        #expect(reminder.nextDay(from: thursday, hasTrainedToday: true, calendar: calendar) == .thursday)
        reminder.days = []
        #expect(reminder.nextDay(from: thursday, hasTrainedToday: false, calendar: calendar) == nil)
    }

    @Test func theWeekStartsWhereTheCalendarSays() {
        var calendar = calendar
        calendar.firstWeekday = 2
        #expect(Weekday.inOrder(of: calendar).first == .monday && Weekday.inOrder(of: calendar).last == .sunday)
        calendar.firstWeekday = 1
        #expect(Weekday.inOrder(of: calendar) == Weekday.allCases)
    }
}
