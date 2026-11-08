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

    /// Reads every Source, remembers what it found and returns the new Matches and the
    /// notifications to send. A Source that can't be read is reported in the result, keeps its
    /// Postings as they were and doesn't stop the others; only a store failure throws.
    public func checkNow() async throws -> CheckResult {
        var reads: [(source: Source, postings: [Posting])] = []
        var failures: [SourceReadFailure] = []
        for source in sources {
            switch await read(source) {
            case .success(let postings):
                reads.append((source, postings))
            case .failure(let failure):
                failures.append(failure)
            }
        }

        let now = clock.now()
        var state = try await store.load()
        var newMatches: [Match] = []
        var sourcesWithNewMatches: [String] = []
        for read in reads {
            let found = state.record(read.postings, from: read.source, at: now)
                .filter { roleFilter.accepts(title: $0.posting.title) }
                .map(Match.init)
            if !found.isEmpty {
                newMatches += found
                sourcesWithNewMatches.append(read.source.name)
            }
        }
        state.purgeClosedPostings(at: now)
        state.lastCheckFinished = now
        try await store.save(state)

        return CheckResult(
            newMatches: newMatches,
            notifications: CheckNotification.forNewMatches(newMatches, sourceNames: sourcesWithNewMatches),
            sourcesNotRead: failures,
            finishedAt: now
        )
    }

    /// Every remembered Match, open or closed, newest first.
    public func matches() async throws -> [Match] {
        try await store.load().matches(passing: roleFilter)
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
