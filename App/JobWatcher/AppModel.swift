import AppKit
import Observation
import WatcherCore

/// Holds what the menu shows. It displays and delivers what Watcher core returns and makes no
/// decisions of its own.
@MainActor
@Observable
final class AppModel {
    private(set) var matches: [Match] = []
    private(set) var sourcesNotRead: [SourceReadFailure] = []
    private(set) var isChecking = false
    private(set) var lastCheckFinished: Date?
    private(set) var errorMessage: String?
    let storeProblem: String?

    /// Bumped whenever a Check refreshes the list, so a slower launch-time load doesn't
    /// overwrite it with older data.
    private var listVersion = 0
    private let watcher: Watcher
    private let notifications: NotificationDelivery

    init(watcher: Watcher, notifications: NotificationDelivery, storeProblem: String?) {
        self.watcher = watcher
        self.notifications = notifications
        self.storeProblem = storeProblem
    }

    /// Shows what was remembered from earlier launches.
    func load() async {
        let version = listVersion
        do {
            let remembered = try await watcher.matches()
            let finished = try await watcher.lastCheckFinished()
            guard version == listVersion else { return }
            matches = remembered
            lastCheckFinished = finished
            AppLog.info("Loaded \(remembered.count) remembered Matches")
        } catch {
            errorMessage = "Couldn't load saved Matches: \(error.localizedDescription)"
            AppLog.error("Loading Matches threw: \(error)")
        }
    }

    func checkNow() async {
        isChecking = true
        defer { isChecking = false }
        AppLog.info("Check Now started")
        do {
            let result = try await watcher.checkNow()
            // Deliver first: the Check is already saved, so its New Postings won't be new again.
            for notification in result.notifications {
                await notifications.deliver(notification)
            }
            listVersion += 1
            matches = try await watcher.matches()
            sourcesNotRead = result.sourcesNotRead
            lastCheckFinished = result.finishedAt
            errorMessage = nil
            AppLog.info("Check Now finished: \(result.newMatches.count) new Matches, \(matches.count) remembered, \(result.sourcesNotRead.count) Sources not read")
            for failure in result.sourcesNotRead {
                AppLog.error(failure.message)
            }
        } catch {
            errorMessage = "Check failed: \(error.localizedDescription)"
            AppLog.error("Check Now threw: \(error)")
        }
    }

    func open(_ match: Match) {
        AppLog.info("Opening \(match.posting.url.absoluteString)")
        _ = NSWorkspace.shared.open(match.posting.url)
    }
}
