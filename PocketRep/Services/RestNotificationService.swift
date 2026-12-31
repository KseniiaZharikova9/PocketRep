import Foundation
import OSLog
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
}

@MainActor
final class RestNotificationService: RestNotifying {
    private let center = UNUserNotificationCenter.current()
    private let defaults: UserDefaults
    private let language: LanguageService
    private let logger: Logger

    init(defaults: UserDefaults = .standard, language: LanguageService, logger: Logger) {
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
            logger.error("Asking for notifications failed: \(error, privacy: .private)")
        }
    }

    func decline() { defaults.set(true, forKey: StorageKeys.wasAskedAboutRestNotifications) }

    /// Without permission the system simply shows nothing.
    func schedule(at date: Date, exercise: LocalizedStringResource) {
        let seconds = date.timeIntervalSinceNow
        guard seconds > 0 else { return cancel() }
        let content = UNMutableNotificationContent()
        content.title = LocalizedStringResource.restAlertTitle.string(in: language.locale)
        content.body = LocalizedStringResource.restAlertBody(exercise: exercise.string(in: language.locale)).string(in: language.locale)
        content.sound = .default
        content.interruptionLevel = .active
        // The same identifier replaces the earlier alert.
        let request = UNNotificationRequest(
            identifier: NotificationConstants.restIsOverIdentifier, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false))
        Task {
            do {
                try await center.add(request)
            } catch {
                logger.error("The rest alert was not scheduled: \(error, privacy: .private)")
            }
        }
    }

    func cancel() {
        center.removePendingNotificationRequests(withIdentifiers: [NotificationConstants.restIsOverIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [NotificationConstants.restIsOverIdentifier])
    }
}
