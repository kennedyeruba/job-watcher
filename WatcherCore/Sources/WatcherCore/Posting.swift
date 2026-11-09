import Foundation

/// A Posting is identified by its Source plus that Source's own ID for it.
public struct PostingIdentity: Hashable, Sendable {
    public let sourceID: SourceID
    public let postingID: String
}

/// One job listed on a Source.
public struct Posting: Hashable, Sendable, Codable, Identifiable {
    public let sourceID: SourceID
    /// The Source's own ID for this Posting.
    public let postingID: String
    public let title: String
    public let company: String
    /// The location as the Source states it, for display; empty when it states none.
    public let location: String
    /// The Posting's locations, one per place it is open to, which the Location Filter judges.
    public let locations: [String]
    /// The Source's own remote flag, where it has one (Lever's workplace type, Ashby's
    /// `isRemote`); nil when the Source doesn't say.
    public let isRemote: Bool?
    public let url: URL
    /// The Posting's whole text, for Sources whose Postings are free text (a Hacker News
    /// comment); nil for the others, whose text stays on the Source.
    public let fullText: String?

    public init(
        sourceID: SourceID, postingID: String, title: String, company: String,
        location: String, locations: [String], isRemote: Bool? = nil, url: URL, fullText: String? = nil
    ) {
        self.sourceID = sourceID
        self.postingID = postingID
        self.title = title
        self.company = company
        self.location = location
        self.locations = locations
        self.isRemote = isRemote
        self.url = url
        self.fullText = fullText
    }

    public var id: PostingIdentity { PostingIdentity(sourceID: sourceID, postingID: postingID) }

    /// "Company · Location", leaving out the location when the Posting states none.
    public var companyAndLocation: String {
        [company, location].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// What job-watcher remembers about one Posting it has seen. Stores persist these as they are.
public struct PostingRecord: Codable, Sendable, Equatable {
    public var posting: Posting
    public var firstSeen: Date
    /// When the Posting disappeared from its Source, making it a Closed Posting; nil while open.
    public var closedAt: Date?
    public var isRead: Bool
    /// A Hidden Match: the owner dismissed it from the list.
    public var isHidden: Bool

    public init(posting: Posting, firstSeen: Date, closedAt: Date?, isRead: Bool, isHidden: Bool = false) {
        self.posting = posting
        self.firstSeen = firstSeen
        self.closedAt = closedAt
        self.isRead = isRead
        self.isHidden = isHidden
    }
}

/// A Posting that passes both the Role Filter and the Location Filter.
public struct Match: Hashable, Sendable, Identifiable {
    public let posting: Posting
    public let firstSeen: Date
    /// Whether the Posting has disappeared from its Source (a Closed Posting).
    public let isClosed: Bool
    public let isRead: Bool

    public var id: PostingIdentity { posting.id }

    init(_ record: PostingRecord) {
        posting = record.posting
        firstSeen = record.firstSeen
        isClosed = record.closedAt != nil
        isRead = record.isRead
    }
}
