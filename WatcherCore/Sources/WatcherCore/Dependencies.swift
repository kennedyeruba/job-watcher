import Foundation

// The three dependencies the app shell injects into Watcher core. Tests inject fakes.

// MARK: HTTP transport

public struct HTTPRequest: Sendable, Hashable {
    public var url: URL

    public init(url: URL) {
        self.url = url
    }
}

public struct HTTPResponse: Sendable, Hashable {
    public var status: Int
    public var body: Data

    public init(status: Int, body: Data) {
        self.status = status
        self.body = body
    }

    var isSuccess: Bool { (200..<300).contains(status) }
}

/// Sends one request and returns the status and body. Throws only when no response arrives.
public protocol HTTPTransport: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}

// MARK: Clock

public protocol WallClock: Sendable {
    func now() -> Date
}

public struct SystemClock: WallClock {
    public init() {}
    public func now() -> Date { Date() }
}

// MARK: Store

/// Everything Watcher core keeps between launches. A store saves and loads it whole and must
/// keep `postings` in the order given.
public struct WatcherState: Codable, Sendable, Equatable {
    public var lastCheckFinished: Date?
    /// Sources whose Baseline has been recorded.
    public var baselinedSources: Set<SourceID>
    /// Every Posting seen and not yet purged, open or closed.
    public var postings: [PostingRecord]
    public var roleFilter: RoleFilter
    public var locationFilter: LocationFilter

    public init(
        lastCheckFinished: Date? = nil,
        baselinedSources: Set<SourceID> = [],
        postings: [PostingRecord] = [],
        roleFilter: RoleFilter = .default,
        locationFilter: LocationFilter = .default
    ) {
        self.lastCheckFinished = lastCheckFinished
        self.baselinedSources = baselinedSources
        self.postings = postings
        self.roleFilter = roleFilter
        self.locationFilter = locationFilter
    }
}

public protocol WatcherStore: Sendable {
    func load() async throws -> WatcherState
    func save(_ state: WatcherState) async throws
}
