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
    private(set) var locationFilter: LocationFilter = .default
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
            let filter = try await watcher.locationFilter()
            guard version == listVersion else { return }
            matches = remembered
            lastCheckFinished = finished
            locationFilter = filter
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

    /// Applies a change to the Location Filter and shows the Matches it gives.
    func changeLocationFilter(_ change: (inout LocationFilter) -> Void) {
        var updated = locationFilter
        change(&updated)
        guard updated != locationFilter else { return }
        locationFilter = updated
        listVersion += 1
        Task { await save(updated) }
    }

    private func save(_ filter: LocationFilter) async {
        do {
            try await watcher.setLocationFilter(filter)
            matches = try await watcher.matches()
            AppLog.info("Location Filter set to \(filter.option.rawValue), Home Region \(filter.homeRegion), no stated location \(filter.countsNoStatedLocation): \(matches.count) Matches")
        } catch {
            errorMessage = "Couldn't save the Location Filter: \(error.localizedDescription)"
            AppLog.error("Saving the Location Filter threw: \(error)")
        }
    }

    func open(_ match: Match) {
        AppLog.info("Opening \(match.posting.url.absoluteString)")
        _ = NSWorkspace.shared.open(match.posting.url)
    }
}
