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

    private let watcher = Watcher(transport: URLSessionTransport(), clock: SystemClock(), store: MemoryStore())

    func checkNow() async {
        isChecking = true
        defer { isChecking = false }
        AppLog.info("Check Now started")
        do {
            let result = try await watcher.checkNow()
            matches = result.matches
            sourcesNotRead = result.sourcesNotRead
            lastCheckFinished = result.finishedAt
            errorMessage = nil
            AppLog.info("Check Now finished: \(result.matches.count) Matches, \(result.sourcesNotRead.count) Sources not read")
            for failure in result.sourcesNotRead {
                AppLog.error(failure.message)
            }
            await NotificationDelivery.shared.deliver(result.notification)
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
