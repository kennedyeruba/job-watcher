import Foundation

public struct SourceID: RawRepresentable, Hashable, Sendable, Codable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
}

/// The family a Source belongs to, which decides how its Postings are read (ADR 0002).
public enum SourceKind: Hashable, Sendable, Codable {
    case greenhouse(boardToken: String)
    case lever(site: String)
    case ashby(boardName: String)
    case weWorkRemotely
    case remoteOK
    case remotive
    case himalayas
    case jobicy
    case hackerNews

    /// The Source kind's name as the owner knows it.
    public var name: String {
        switch self {
        case .greenhouse: "Greenhouse"
        case .lever: "Lever"
        case .ashby: "Ashby"
        case .weWorkRemotely: "We Work Remotely"
        case .remoteOK: "Remote OK"
        case .remotive: "Remotive"
        case .himalayas: "Himalayas"
        case .jobicy: "Jobicy"
        case .hackerNews: "Hacker News “Who is hiring”"
        }
    }

    /// The public jobs page for the owner to open: the company's page on its board system, or
    /// the remote-jobs board's own listing.
    public var pageURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        switch self {
        case .greenhouse(let boardToken):
            components.host = "job-boards.greenhouse.io"
            components.path = "/\(boardToken)"
        case .lever(let site):
            components.host = "jobs.lever.co"
            components.path = "/\(site)"
        case .ashby(let boardName):
            components.host = "jobs.ashbyhq.com"
            components.path = "/\(boardName)"
        case .weWorkRemotely:
            components.host = "weworkremotely.com"
            components.path = "/categories/remote-full-stack-programming-jobs"
        case .remoteOK:
            components.host = "remoteok.com"
            components.path = "/remote-dev-jobs"
        case .remotive:
            components.host = "remotive.com"
            components.path = "/remote-jobs/software-development"
        case .himalayas:
            components.host = "himalayas.app"
            components.path = "/jobs"
        case .jobicy:
            components.host = "jobicy.com"
            components.path = "/jobs"
        case .hackerNews:
            components.host = "news.ycombinator.com"
            components.path = "/submitted"
            components.queryItems = [URLQueryItem(name: "id", value: "whoishiring")]
        }
        return components.url!
    }

    /// How often this Source kind permits being read, as the Source states it; nil when it
    /// states none.
    public var fetchAllowance: FetchAllowance? {
        switch self {
        case .remotive: .oncePer(hours: 6)
        case .jobicy: .oncePer(hours: 1)
        case .greenhouse, .lever, .ashby, .weWorkRemotely, .remoteOK, .himalayas, .hackerNews: nil
        }
    }

    /// The company's identifier on its board system; nil for a remote-jobs board, which is a
    /// single Source.
    var boardToken: String? {
        switch self {
        case .greenhouse(let boardToken): boardToken
        case .lever(let site): site
        case .ashby(let boardName): boardName
        case .weWorkRemotely, .remoteOK, .remotive, .himalayas, .jobicy, .hackerNews: nil
        }
    }

    /// What makes a Source of this kind unique, ignoring case.
    var identity: String {
        if let boardToken { return "\(name.lowercased()):\(boardToken.lowercased())" }
        if self == .hackerNews { return "hackernews" }
        return name.lowercased().filter { !$0.isWhitespace }
    }

    /// Reads a Source of this kind through `fetch`, which gives a successful response's body
    /// and throws when a request fails. A read fails if any request does, because a partial
    /// read would make the missing Postings look closed. `known` holds the Postings already
    /// remembered for the Source by their IDs, so a kind that reads one request per Posting
    /// (Hacker News) can skip the ones it already has.
    func read(
        for source: Source, homeRegion: HomeRegion, known: [String: Posting], using fetch: @escaping SourceFetch
    ) async throws -> [Posting] {
        if self == .hackerNews {
            return try await HackerNews.read(for: source, known: known, using: fetch)
        }
        var bodies: [Data] = []
        for request in requests(homeRegion: homeRegion) {
            bodies.append(try await fetch(request))
        }
        return try postings(from: bodies, of: source)
    }

    /// The requests one read of a Source of this kind sends, for the kinds that send a fixed set.
    private func requests(homeRegion: HomeRegion) -> [HTTPRequest] {
        switch self {
        case .greenhouse(let boardToken): [GreenhouseBoard.request(boardToken: boardToken)]
        case .lever(let site): [LeverSite.request(site: site)]
        case .ashby(let boardName): [AshbyBoard.request(boardName: boardName)]
        case .weWorkRemotely: WeWorkRemotely.requests()
        case .remoteOK: [RemoteOK.request()]
        case .remotive: [Remotive.request()]
        case .himalayas: Himalayas.requests(homeRegion: homeRegion)
        case .jobicy: [Jobicy.request()]
        case .hackerNews: []
        }
    }

    /// The Postings in the responses to `requests(homeRegion:)`, in the same order.
    private func postings(from bodies: [Data], of source: Source) throws -> [Posting] {
        let parse: (Data, Source) throws -> [Posting] = switch self {
        case .greenhouse: GreenhouseBoard.postings(from:of:)
        case .lever: LeverSite.postings(from:of:)
        case .ashby: AshbyBoard.postings(from:of:)
        case .weWorkRemotely: WeWorkRemotely.postings(from:of:)
        case .remoteOK: RemoteOK.postings(from:of:)
        case .remotive: Remotive.postings(from:of:)
        case .himalayas: Himalayas.postings(from:of:)
        case .jobicy: Jobicy.postings(from:of:)
        case .hackerNews: { _, _ in [] }
        }
        return try bodies.flatMap { try parse($0, source) }
    }
}

/// Sends one request of a Source read and gives the body of a successful response; throws when
/// the request fails, which fails the read.
typealias SourceFetch = @Sendable (HTTPRequest) async throws -> Data

/// One place being watched.
public struct Source: Hashable, Sendable, Codable, Identifiable {
    /// The Source kind plus its board token, ignoring case, so the same board can't be added
    /// twice; a remote-jobs board's kind alone.
    public let id: SourceID
    public let name: String
    public let kind: SourceKind

    init(name: String, kind: SourceKind) {
        self.id = SourceID(rawValue: kind.identity)
        self.name = name
        self.kind = kind
    }

    /// The Sources added on first run (spec stories 1 and 2). A store from before a Source was
    /// recommended gets it on its next launch.
    static let recommended: [Source] = companyBoards + remoteJobBoards

    /// Spec story 2, with the tokens verified in `docs/research/company-boards.txt`.
    static let companyBoards: [Source] = [
        Source(name: "Canonical", kind: .greenhouse(boardToken: "canonical")),
        Source(name: "Supabase", kind: .ashby(boardName: "supabase")),
        Source(name: "Zapier", kind: .ashby(boardName: "zapier")),
        Source(name: "Oyster", kind: .ashby(boardName: "oyster")),
        Source(name: "PostHog", kind: .ashby(boardName: "posthog")),
        Source(name: "Automattic", kind: .greenhouse(boardToken: "automatticcareers")),
        Source(name: "Wikimedia", kind: .greenhouse(boardToken: "wikimedia")),
        Source(name: "Sourcegraph", kind: .greenhouse(boardToken: "sourcegraph91")),
    ]

    /// Spec story 1's remote-jobs boards (ticket 06) and Hacker News "Who is hiring" (ticket 07).
    static let remoteJobBoards: [Source] = [
        SourceKind.weWorkRemotely, .remoteOK, .remotive, .himalayas, .jobicy, .hackerNews,
    ].map { Source(name: $0.name, kind: $0) }
}

/// What job-watcher keeps about a Source being watched. Stores persist these as they are.
public struct SourceRecord: Codable, Sendable, Equatable, Identifiable {
    public var source: Source
    /// A turned-off Source isn't read by Checks but keeps its Postings.
    public var isOn: Bool
    /// When a Check last read this Source successfully.
    public var lastSuccessfulRead: Date?
    /// When a Check last tried to read this Source, successfully or not; what its Fetch
    /// Allowance counts from. Nil in records saved before ticket 08.
    public var lastRead: Date?
    /// Reads in a row that failed; nil in records saved before ticket 09, meaning none.
    public var consecutiveFailures: Int?

    public var id: SourceID { source.id }

    /// How many failed reads in a row make a Failing Source (spec story 9).
    static let failuresToFail = 2

    /// A Failing Source: its recent reads have failed `failuresToFail` times in a row.
    public var isFailing: Bool { (consecutiveFailures ?? 0) >= Self.failuresToFail }

    public init(
        source: Source, isOn: Bool, lastSuccessfulRead: Date?, lastRead: Date? = nil, consecutiveFailures: Int? = nil
    ) {
        self.source = source
        self.isOn = isOn
        self.lastSuccessfulRead = lastSuccessfulRead
        self.lastRead = lastRead
        self.consecutiveFailures = consecutiveFailures
    }
}
