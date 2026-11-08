import Foundation

public struct SourceID: RawRepresentable, Hashable, Sendable, Codable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
}

/// The family a Source belongs to, which decides how its Postings are read (ADR 0002).
public enum SourceKind: Hashable, Sendable {
    case greenhouse(boardToken: String)
}

/// One place being watched.
public struct Source: Hashable, Sendable, Identifiable {
    public let id: SourceID
    public let name: String
    public let kind: SourceKind

    init(name: String, kind: SourceKind) {
        switch kind {
        case .greenhouse(let boardToken):
            self.id = SourceID(rawValue: "greenhouse:\(boardToken)")
        }
        self.name = name
        self.kind = kind
    }

    /// The single hard-coded Source of the walking skeleton.
    static let canonicalGreenhouse = Source(name: "Canonical", kind: .greenhouse(boardToken: "canonical"))
}

extension SourceKind {
    func request() -> HTTPRequest {
        switch self {
        case .greenhouse(let boardToken):
            return GreenhouseBoard.request(boardToken: boardToken)
        }
    }

    func postings(from body: Data, of source: Source) throws -> [Posting] {
        switch self {
        case .greenhouse:
            return try GreenhouseBoard.postings(from: body, of: source)
        }
    }
}
