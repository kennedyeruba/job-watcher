import Foundation

/// Watcher core's single interface: the app shell and the tests both drive job-watcher through it.
public actor Watcher {
    private let transport: any HTTPTransport
    private let clock: any WallClock
    private let store: any WatcherStore
    private let sources: [Source] = [.canonicalGreenhouse]
    private let roleFilter: RoleFilter = .default

    public init(transport: any HTTPTransport, clock: any WallClock, store: any WatcherStore) {
        self.transport = transport
        self.clock = clock
        self.store = store
    }

    /// Reads every Source and returns its Matches. A Source that can't be read is reported in
    /// the result and doesn't stop the others; only a store failure throws.
    public func checkNow() async throws -> CheckResult {
        var matches: [Match] = []
        var failures: [SourceReadFailure] = []

        for source in sources {
            switch await read(source) {
            case .success(let postings):
                matches += postings
                    .filter { roleFilter.accepts(title: $0.title) }
                    .map { Match(posting: $0) }
            case .failure(let failure):
                failures.append(failure)
            }
        }

        let finishedAt = clock.now()
        var state = try await store.load()
        state.lastCheckFinished = finishedAt
        try await store.save(state)

        let matchedSourceIDs = Set(matches.map(\.posting.sourceID))
        let notification = CheckNotification.summarising(
            matches: matches,
            matchedSourceNames: sources.filter { matchedSourceIDs.contains($0.id) }.map(\.name),
            notReadSourceNames: failures.map(\.source.name),
            sourcesChecked: sources.count
        )
        return CheckResult(matches: matches, sourcesNotRead: failures, notification: notification, finishedAt: finishedAt)
    }

    /// When the most recent Check finished, if one ever has.
    public func lastCheckFinished() async throws -> Date? {
        try await store.load().lastCheckFinished
    }

    private func read(_ source: Source) async -> Result<[Posting], SourceReadFailure> {
        let response: HTTPResponse
        do {
            response = try await transport.send(source.kind.request())
        } catch {
            return .failure(SourceReadFailure(source: source, reason: .transport(error.localizedDescription)))
        }
        guard response.isSuccess else {
            return .failure(SourceReadFailure(source: source, reason: .status(response.status)))
        }
        do {
            return .success(try source.kind.postings(from: response.body, of: source))
        } catch {
            return .failure(SourceReadFailure(source: source, reason: .unreadable))
        }
    }
}
