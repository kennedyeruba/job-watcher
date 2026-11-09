import Foundation

/// Whether the owner lets job-watcher send notifications, as macOS reports it.
public enum NotificationPermission: Sendable, Equatable {
    /// Not asked yet.
    case notAsked
    case allowed
    /// Declined, or turned off later in System Settings.
    case denied
}

/// The note the list shows when notifications are off (spec story 51), or nil when there's
/// nothing to say.
public struct NotificationNote: Sendable, Equatable {
    public let text: String

    public static func forPermission(_ permission: NotificationPermission) -> NotificationNote? {
        guard permission == .denied else { return nil }
        return NotificationNote(
            text: "Notifications are off, so Job Watcher can't tell you about new roles. "
                + "Turn them on in System Settings › Notifications › Job Watcher.")
    }
}
