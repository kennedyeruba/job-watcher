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

    /// The Source kind's name as the owner knows it.
    public var name: String {
        switch self {
        case .greenhouse: "Greenhouse"
        case .lever: "Lever"
        case .ashby: "Ashby"
        }
    }

    /// The company's public jobs page on its board system, for the owner to open.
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
        }
        return components.url!
    }

    /// The company's identifier on its board system.
    var token: String {
        switch self {
        case .greenhouse(let boardToken): boardToken
        case .lever(let site): site
        case .ashby(let boardName): boardName
        }
    }

    func request() -> HTTPRequest {
        switch self {
        case .greenhouse(let boardToken): GreenhouseBoard.request(boardToken: boardToken)
        case .lever(let site): LeverSite.request(site: site)
        case .ashby(let boardName): AshbyBoard.request(boardName: boardName)
        }
    }

    func postings(from body: Data, of source: Source) throws -> [Posting] {
        switch self {
        case .greenhouse: return try GreenhouseBoard.postings(from: body, of: source)
        case .lever: return try LeverSite.postings(from: body, of: source)
        case .ashby: return try AshbyBoard.postings(from: body, of: source)
        }
    }
}

/// One place being watched.
public struct Source: Hashable, Sendable, Codable, Identifiable {
    /// The Source kind plus its token, ignoring case: the same board can't be added twice.
    public let id: SourceID
    public let name: String
    public let kind: SourceKind

    init(name: String, kind: SourceKind) {
        self.id = SourceID(rawValue: "\(kind.name.lowercased()):\(kind.token.lowercased())")
        self.name = name
        self.kind = kind
    }

    /// Spec story 2, with the tokens verified in `docs/research/company-boards.txt`.
    static let recommended: [Source] = [
        Source(name: "Canonical", kind: .greenhouse(boardToken: "canonical")),
        Source(name: "Supabase", kind: .ashby(boardName: "supabase")),
        Source(name: "Zapier", kind: .ashby(boardName: "zapier")),
        Source(name: "Oyster", kind: .ashby(boardName: "oyster")),
        Source(name: "PostHog", kind: .ashby(boardName: "posthog")),
        Source(name: "Automattic", kind: .greenhouse(boardToken: "automatticcareers")),
        Source(name: "Wikimedia", kind: .greenhouse(boardToken: "wikimedia")),
        Source(name: "Sourcegraph", kind: .greenhouse(boardToken: "sourcegraph91")),
    ]
}

/// What job-watcher keeps about a Source being watched. Stores persist these as they are.
public struct SourceRecord: Codable, Sendable, Equatable, Identifiable {
    public var source: Source
    /// A turned-off Source isn't read by Checks but keeps its Postings.
    public var isOn: Bool
    /// When a Check last read this Source successfully.
    public var lastSuccessfulRead: Date?

    public var id: SourceID { source.id }

    public init(source: Source, isOn: Bool, lastSuccessfulRead: Date?) {
        self.source = source
        self.isOn = isOn
        self.lastSuccessfulRead = lastSuccessfulRead
    }
}
