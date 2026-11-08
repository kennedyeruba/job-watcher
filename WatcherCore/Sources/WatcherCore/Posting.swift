import Foundation

/// A Posting is identified by its Source plus that Source's own ID for it.
public struct PostingIdentity: Hashable, Sendable {
    public let sourceID: SourceID
    public let postingID: String
}

/// One job listed on a Source.
public struct Posting: Hashable, Sendable, Identifiable {
    public let sourceID: SourceID
    /// The Source's own ID for this Posting.
    public let postingID: String
    public let title: String
    public let company: String
    /// The location as the Source states it; empty when it states none.
    public let location: String
    public let url: URL

    public var id: PostingIdentity { PostingIdentity(sourceID: sourceID, postingID: postingID) }

    /// "Company · Location", leaving out the location when the Posting states none.
    public var companyAndLocation: String {
        [company, location].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// A Posting that passes the Role Filter (and, from ticket 03, the Location Filter).
public struct Match: Hashable, Sendable, Identifiable {
    public let posting: Posting

    public var id: PostingIdentity { posting.id }
}
