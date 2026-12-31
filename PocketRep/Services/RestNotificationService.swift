import Foundation
import UserNotifications

/// Tells the user that the rest is over while the app is closed or the screen is locked.
@MainActor
protocol RestNotifying {
    /// True until the user was asked once.
    func shouldAsk() async -> Bool
    func ask() async
    /// Remembers a "Not now", so the question does not come back.
    func decline()
    func schedule(at date: Date, exercise: LocalizedStringResource)
    func cancel()
    /// Returns when the system knows about the last change.
    func finishUpdating() async
}

@MainActor
final class RestNotificationService: RestNotifying {
    private let center = UNUserNotificationCenter.current()
    private let defaults: UserDefaults
    private let language: LanguageService
    private let logger: any AppLogger
    /// Changes one after the other, so an older one never comes last.
    private var updates: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, language: LanguageService, logger: any AppLogger) {
        self.defaults = defaults
        self.language = language
        self.logger = logger
    }

    func shouldAsk() async -> Bool {
        guard !defaults.bool(forKey: StorageKeys.wasAskedAboutRestNotifications) else { return false }
        return await center.notificationSettings().authorizationStatus == .notDetermined
    }

    func ask() async {
        defaults.set(true, forKey: StorageKeys.wasAskedAboutRestNotifications)
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            logger.report(.notificationsNotAsked, cause: error)
        }
    }

    func decline() { defaults.set(true, forKey: StorageKeys.wasAskedAboutRestNotifications) }

    /// Without permission the system simply shows nothing.
    func schedule(at date: Date, exercise: LocalizedStringResource) {
        guard date > .now else { return cancel() }
        let title = LocalizedStringResource.restAlertTitle.string(in: language.locale)
        let body = LocalizedStringResource.restAlertBody(exercise: exercise.string(in: language.locale)).string(in: language.locale)
        change { [logger] in
            do {
                try await Self.add(title: title, body: body, at: date)
            } catch {
                logger.report(.restAlertNotScheduled, cause: error)
            }
        }
    }

    func cancel() { change { await Self.remove() } }

    func finishUpdating() async { await updates?.value }

    private func change(_ update: @escaping @MainActor () async -> Void) {
        let previous = updates
        updates = Task {
            await previous?.value
            await update()
        }
    }

    @concurrent private static func add(title: String, body: String, at date: Date) async throws {
        let seconds = date.timeIntervalSinceNow
        guard seconds > 0 else { return await remove() }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .active
        // The same identifier replaces the earlier alert.
        let request = UNNotificationRequest(
            identifier: NotificationConstants.restIsOverIdentifier, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false))
        try await UNUserNotificationCenter.current().add(request)
    }

    /// Removing waits for an answer of the system. On the main actor a slow answer would stop the whole app.
    @concurrent private static func remove() async {
        let center = UNUserNotificationCenter.current(), identifiers = [NotificationConstants.restIsOverIdentifier]
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
