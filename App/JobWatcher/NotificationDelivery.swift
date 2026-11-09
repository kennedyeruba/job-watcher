import AppKit
import UserNotifications
import WatcherCore

/// Delivers the notifications Watcher core asks for and opens what they point at when clicked.
final class NotificationDelivery: NSObject, UNUserNotificationCenterDelegate, Sendable {
    private static let postingURLKey = "postingURL"

    /// Opens job-watcher's list; called when a summary notification is clicked.
    private let openList: @MainActor @Sendable () -> Void

    init(openList: @escaping @MainActor @Sendable () -> Void) {
        self.openList = openList
    }

    func becomeDelegate() {
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            AppLog.info("Notification permission granted: \(granted)")
        } catch {
            AppLog.error("Notification permission request failed: \(error.localizedDescription)")
        }
    }

    /// Whether the owner lets job-watcher send notifications, as macOS reports it now.
    func permission() async -> NotificationPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .denied
        default: .allowed
        }
    }

    func deliver(_ notification: CheckNotification) async {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        if case .posting(let url) = notification.opens {
            content.userInfo = [Self.postingURLKey: url.absoluteString]
        }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
            AppLog.info("Notification delivered: \(notification.title)")
        } catch {
            AppLog.error("Notification failed: \(error.localizedDescription)")
        }
    }

    // Show banners even while the list is open (the app counts as frontmost then).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let url = (response.notification.request.content.userInfo[Self.postingURLKey] as? String).flatMap { URL(string: $0) }
        AppLog.info("Notification clicked, opening \(url?.absoluteString ?? "the list")")
        let openList = self.openList
        await MainActor.run {
            if let url {
                _ = NSWorkspace.shared.open(url)
            } else {
                openList()
            }
        }
    }
}
