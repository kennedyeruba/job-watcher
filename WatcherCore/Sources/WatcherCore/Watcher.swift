import Foundation

/// Watcher core's single interface: the app shell and the tests both drive job-watcher through it.
public actor Watcher {
    private let transport: any HTTPTransport
    private let clock: any WallClock
    private let store: any WatcherStore
    /// Reads the clock's dates as times of day, for the Daily Check.
    private let calendar: Calendar

    /// Operations run one at a time; otherwise their awaits would let one overwrite another's
    /// save.
    private var isBusy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    public init(
        transport: any HTTPTransport, clock: any WallClock, store: any WatcherStore, calendar: Calendar = .current
    ) {
        self.transport = transport
        self.clock = clock
        self.store = store
        self.calendar = calendar
    }

    // MARK: Checks

    /// Reads every Source that is on, remembers what it found and returns the new Matches and
    /// the notifications to send, including one for Sources that have just become Failing
    /// Sources. Sources read less than their Fetch Allowance ago are read only
    /// with `.checkAnyway`; `checkNowPreview()` names them first, so the owner can choose. A
    /// Source that can't be read is reported in the result, keeps its Postings as they were and
    /// doesn't stop the others; only a store failure throws.
    public func checkNow(_ withinFetchAllowance: FetchAllowanceChoice = .checkAnyway) async throws -> CheckResult {
        try await exclusively {
            var state = try await loadState()
            let result = await check(&state, withinFetchAllowance: withinFetchAllowance)
            try await store.save(state)
            return result
        }
    }

    /// The Sources Check Now would read sooner than their Fetch Allowance permits (spec stories
    /// 17–18); when there are none, Check Now can run without asking.
    public func checkNowPreview() async throws -> [SourceWithinFetchAllowance] {
        try await exclusively { try await loadState().sourcesWithinFetchAllowance(at: clock.now()) }
    }

    /// Runs the Daily Check if it is due, and returns nil otherwise. It skips Sources read less
    /// than their Fetch Allowance ago. The app shell calls this on a timer, at launch and on wake.
    public func runDailyCheckIfDue() async throws -> CheckResult? {
        try await exclusively {
            var state = try await loadState()
            guard state.isDailyCheckDue(at: clock.now(), calendar: calendar) else { return nil }
            let result = await check(&state, withinFetchAllowance: .skipThem)
            state.lastDailyCheck = result.finishedAt
            try await store.save(state)
            return result
        }
    }

    /// When the Daily Check is next due: now if it already is.
    public func nextDailyCheck() async throws -> Date {
        try await exclusively { try await loadState().nextDailyCheck(after: clock.now(), calendar: calendar) }
    }

    public func dailyCheckTime() async throws -> DailyCheckTime {
        try await exclusively { try await loadState().dailyCheckTime }
    }

    /// Changes the time of day of the Daily Check. A Daily Check already run today still counts.
    public func setDailyCheckTime(_ time: DailyCheckTime) async throws {
        try await changeState { $0.dailyCheckTime = time }
    }

    /// One Check of `state`'s Sources, recorded in `state`.
    private func check(_ state: inout WatcherState, withinFetchAllowance: FetchAllowanceChoice) async -> CheckResult {
        let skipped = withinFetchAllowance == .skipThem ? state.sourcesWithinFetchAllowance(at: clock.now()) : []
        let skippedIDs = Set(skipped.map(\.source.id))
        var reads: [(source: Source, postings: [Posting])] = []
        var failures: [SourceReadFailure] = []
        var attempted: [SourceID] = []
        for record in state.sources where record.isOn && !skippedIDs.contains(record.id) {
            attempted.append(record.id)
            switch await read(record.source, in: state) {
            case .success(let postings):
                reads.append((record.source, postings))
            case .failure(let failure):
                failures.append(failure)
            }
        }

        let now = clock.now()
        var nowFailing: [SourceReadFailure] = []
        for id in attempted {
            state.noteRead(of: id, at: now)
            let failure = failures.first { $0.source.id == id }
            if state.noteReadOutcome(of: id, failed: failure != nil), let failure {
                nowFailing.append(failure)
            }
        }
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

        return CheckResult(
            newMatches: newMatches,
            notifications: CheckNotification.forNewMatches(newMatches, sourceNames: sourcesWithNewMatches)
                + CheckNotification.forNowFailing(nowFailing),
            sourcesNotRead: failures,
            sourcesNowFailing: nowFailing.map(\.source),
            sourcesSkipped: skipped,
            finishedAt: now
        )
    }

    /// When the most recent Check finished, if one ever has.
    public func lastCheckFinished() async throws -> Date? {
        try await exclusively { try await loadState().lastCheckFinished }
    }

    // MARK: Matches

    /// Every remembered Match, open or closed, newest first, leaving out Hidden Matches;
    /// from one Source when `sourceID` is given (spec stories 54–55).
    public func matches(of sourceID: SourceID? = nil) async throws -> [Match] {
        try await exclusively { try await loadState().matches(of: sourceID) }
    }

    /// How many Matches in the list are Unread, for the menu-bar icon (spec story 53).
    public func unreadCount() async throws -> Int {
        try await exclusively { try await loadState().unreadCount }
    }

    /// Marks Matches Read, as opening one does (spec stories 56–57).
    public func markRead(_ ids: Set<PostingIdentity>) async throws {
        try await changeState { $0.setRead(ids, isRead: true) }
    }

    public func markUnread(_ ids: Set<PostingIdentity>) async throws {
        try await changeState { $0.setRead(ids, isRead: false) }
    }

    /// Marks every Match in the list Read, from one Source when `sourceID` is given.
    public func markAllRead(of sourceID: SourceID? = nil) async throws {
        try await changeState { $0.markAllRead(of: sourceID) }
    }

    /// Hides a Match from the list (spec story 58).
    public func hide(_ id: PostingIdentity) async throws {
        try await changeState { $0.hide(id) }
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
            let result = await read(source, in: state)
            state.noteRead(of: source.id, at: clock.now())
            if case .failure = result {
                _ = state.noteReadOutcome(of: source.id, failed: true)
            } else {
                _ = state.noteReadOutcome(of: source.id, failed: false)
            }
            switch result {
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

    // MARK: First run

    /// True the first time it is asked, and never again: job-watcher launches at login by
    /// default (spec story 60), so the app shell registers it on first run only, and the
    /// owner's later choice in settings stands.
    public func claimFirstRunLaunchAtLogin() async throws -> Bool {
        try await exclusively {
            var state = try await loadState()
            guard !state.hasSetUpLaunchAtLogin else { return false }
            state.hasSetUpLaunchAtLogin = true
            try await store.save(state)
            return true
        }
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
