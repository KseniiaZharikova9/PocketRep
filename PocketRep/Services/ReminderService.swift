import Foundation
import Observation
import UserNotifications

@MainActor
protocol ReminderStoring {
    func load() -> TrainingReminder?
    func save(_ reminder: TrainingReminder)
}

@MainActor
struct ReminderStore: ReminderStoring {
    var defaults = UserDefaults.standard

    func load() -> TrainingReminder? {
        defaults.data(forKey: StorageKeys.trainingReminder).flatMap { try? JSONDecoder().decode(TrainingReminder.self, from: $0) }
    }

    func save(_ reminder: TrainingReminder) { defaults.set(try? JSONEncoder().encode(reminder), forKey: StorageKeys.trainingReminder) }
}

/// For a start with a made-up user.
@MainActor
struct ForgettingReminderStore: ReminderStoring {
    func load() -> TrainingReminder? { nil }
    func save(_ reminder: TrainingReminder) {}
}

@MainActor
protocol ReminderAlerting {
    /// - Returns: false when the user does not want alerts from this app.
    func ask() async -> Bool
    /// Replaces all earlier reminders.
    func schedule(_ reminder: TrainingReminder, title: String, body: String) async
}

/// The one owner of the training days and their reminder.
@MainActor
@Observable
final class ReminderService {
    private(set) var settings: TrainingReminder
    /// The user wanted a reminder, but the system does not let this app show alerts.
    private(set) var isRefused = false
    private let store: any ReminderStoring
    private let alerts: any ReminderAlerting
    private let language: LanguageService
    /// One change after the other, so an older one never comes last.
    private var updates: Task<Void, Never>?

    init(store: any ReminderStoring, alerts: any ReminderAlerting, language: LanguageService) {
        self.store = store
        self.alerts = alerts
        self.language = language
        settings = store.load() ?? TrainingReminder()
    }

    func toggle(_ day: Weekday) { change { $0.days.formSymmetricDifference([day]) } }
    func setTime(hour: Int, minute: Int) { change { ($0.hour, $0.minute) = (hour, minute) } }

    func setOn(_ isOn: Bool) async {
        isRefused = false
        if isOn, !(await alerts.ask()) {
            isRefused = true
            return
        }
        change { $0.isOn = isOn }
    }

    /// A reminder that is already waiting has to speak the new language.
    func languageChanged() { if settings.isOn { schedule() } }

    func finishUpdating() async { await updates?.value }

    private func change(_ change: (inout TrainingReminder) -> Void) {
        let old = settings
        change(&settings)
        guard settings != old else { return }
        store.save(settings)
        if settings.isOn || old.isOn { schedule() }
    }

    private func schedule() {
        let previous = updates, settings = settings
        let title = LocalizedStringResource.reminderAlertTitle.string(in: language.locale)
        let body = LocalizedStringResource.reminderAlertBody.string(in: language.locale)
        updates = Task {
            await previous?.value
            await alerts.schedule(settings, title: title, body: body)
        }
    }
}

/// Repeats every week on the iPhone itself.
@MainActor
struct ReminderAlerts: ReminderAlerting {
    let logger: any AppLogger

    func ask() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            logger.report(.notificationsNotAsked, cause: error)
            return false
        }
    }

    func schedule(_ reminder: TrainingReminder, title: String, body: String) async {
        do {
            try await Self.replace(reminder, title: title, body: body)
        } catch {
            logger.report(.reminderNotScheduled, cause: error)
        }
    }

    @concurrent private static func replace(_ reminder: TrainingReminder, title: String, body: String) async throws {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Weekday.allCases.map(identifier))
        guard reminder.isOn else { return }
        for day in reminder.days {
            let content = UNMutableNotificationContent()
            (content.title, content.body, content.sound) = (title, body, .default)
            let time = DateComponents(hour: reminder.hour, minute: reminder.minute, weekday: day.rawValue)
            try await center.add(
                UNNotificationRequest(
                    identifier: identifier(day), content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)))
        }
    }

    private nonisolated static func identifier(_ day: Weekday) -> String {
        NotificationConstants.trainingDayIdentifier + "\(day.rawValue)"
    }
}
