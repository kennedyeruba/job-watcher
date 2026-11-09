import Foundation

/// Watcher core's single interface: the app shell and the tests both drive job-watcher through it.
public actor Watcher {
    private let transport: any HTTPTransport
    private let clock: any WallClock
    private let store: any WatcherStore

    /// Operations run one at a time; otherwise their awaits would let one overwrite another's
    /// save.
    private var isBusy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    public init(transport: any HTTPTransport, clock: any WallClock, store: any WatcherStore) {
        self.transport = transport
        self.clock = clock
        self.store = store
    }

    // MARK: Checks

    /// Reads every Source that is on, remembers what it found and returns the new Matches and
    /// the notifications to send. A Source that can't be read is reported in the result, keeps
    /// its Postings as they were and doesn't stop the others; only a store failure throws.
    public func checkNow() async throws -> CheckResult {
        try await exclusively {
            var state = try await loadState()
            var reads: [(source: Source, postings: [Posting])] = []
            var failures: [SourceReadFailure] = []
            for record in state.sources where record.isOn {
                switch await read(record.source, in: state) {
                case .success(let postings):
                    reads.append((record.source, postings))
                case .failure(let failure):
                    failures.append(failure)
                }
            }

            let now = clock.now()
            var newMatches: [Match] = []
            var sourcesWithNewMatches: [String] = []
            for read in reads {
                state.noteSuccessfulRead(of: read.source.id, at: now)
                let newPostings = state.record(read.postings, from: read.source, at: now)
                let found = newPostings
                    .filter { state.isMatch($0.posting) }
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
    }

    /// When the most recent Check finished, if one ever has.
    public func lastCheckFinished() async throws -> Date? {
        try await exclusively { try await loadState().lastCheckFinished }
    }

    // MARK: Matches

    /// Every remembered Match, open or closed, newest first.
    public func matches() async throws -> [Match] {
        try await exclusively { try await loadState().matches() }
    }

    /// How many Postings each Source lists and how many of its Matches are remembered, for
    /// every Source in the order they were added.
    public func sourceCounts() async throws -> [SourceCount] {
        try await exclusively { try await loadState().sourceCounts() }
    }

    // MARK: Sources

    /// The Sources being watched, in the order they were added.
    public func sources() async throws -> [SourceRecord] {
        try await exclusively { try await loadState().sources }
    }

    /// Adds the Source a pasted link points to (a Greenhouse, Lever or Ashby company board, or
    /// one of the remote-jobs boards, so a removed one can be added back) and reads it
    /// straight away, so its Postings become its Baseline without notifying. If that read
    /// fails, the next successful read is the Baseline.
    public func addSource(fromLink link: String) async throws -> AddedSource {
        try await exclusively {
            var state = try await loadState()
            let source = try state.addSource(fromLink: link)
            var readFailure: SourceReadFailure?
            switch await read(source, in: state) {
            case .success(let postings):
                let now = clock.now()
                state.noteSuccessfulRead(of: source.id, at: now)
                _ = state.record(postings, from: source, at: now)
            case .failure(let failure):
                readFailure = failure
            }
            try await store.save(state)
            return AddedSource(source: source, readFailure: readFailure)
        }
    }

    /// Removes a Source and its Matches.
    public func removeSource(_ id: SourceID) async throws {
        try await changeState { $0.removeSource(id) }
    }

    /// Turns a Source on or off. A Source that is off isn't read but keeps its Matches.
    public func setSource(_ id: SourceID, isOn: Bool) async throws {
        try await changeState { $0.setSource(id, isOn: isOn) }
    }

    // MARK: Filters

    public func roleFilter() async throws -> RoleFilter {
        try await exclusively { try await loadState().roleFilter }
    }

    /// Changes the Role Filter, tidying its keywords; `matches()` reflects it straight away.
    /// Postings that start matching keep the Read state they were recorded with, and changing
    /// a filter never notifies.
    public func setRoleFilter(_ filter: RoleFilter) async throws {
        try await changeState { $0.roleFilter = filter.tidied() }
    }

    public func locationFilter() async throws -> LocationFilter {
        try await exclusively { try await loadState().locationFilter }
    }

    /// Changes the Location Filter; `matches()` reflects it straight away.
    public func setLocationFilter(_ filter: LocationFilter) async throws {
        try await changeState { $0.locationFilter = filter }
    }

    // MARK: Internals

    /// Loads the state, adding the recommended Sources on first run.
    private func loadState() async throws -> WatcherState {
        var state = try await store.load()
        if state.seedRecommendedSourcesIfNeeded() {
            try await store.save(state)
        }
        return state
    }

    private func changeState(_ change: (inout WatcherState) -> Void) async throws {
        try await exclusively {
            var state = try await loadState()
            change(&state)
            try await store.save(state)
        }
    }

    private func exclusively<Result: Sendable>(_ operation: () async throws -> Result) async throws -> Result {
        await beginExclusive()
        defer { endExclusive() }
        return try await operation()
    }

    private func beginExclusive() async {
        guard isBusy else {
            isBusy = true
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    private func endExclusive() {
        if waiting.isEmpty {
            isBusy = false
        } else {
            waiting.removeFirst().resume()
        }
    }

    private func read(_ source: Source, in state: WatcherState) async -> Swift.Result<[Posting], SourceReadFailure> {
        let transport = self.transport
        let fetch: SourceFetch = { request in
            let response: HTTPResponse
            do {
                response = try await transport.send(request)
            } catch {
                throw ReadStopped(reason: .transport(error.localizedDescription))
            }
            guard response.isSuccess else { throw ReadStopped(reason: .status(response.status)) }
            return response.body
        }
        do {
            return .success(try await source.kind.read(
                for: source, homeRegion: state.locationFilter.homeRegion,
                known: state.knownPostings(of: source.id), using: fetch))
        } catch let stopped as ReadStopped {
            return .failure(SourceReadFailure(source: source, reason: stopped.reason))
        } catch {
            return .failure(SourceReadFailure(source: source, reason: .unreadable))
        }
    }
}

/// A request of a Source read that got no successful response.
private struct ReadStopped: Error {
    let reason: SourceReadFailure.Reason
}
