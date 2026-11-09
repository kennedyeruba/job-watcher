import Foundation

/// How job-watcher decides what is new: by unseen Posting ID, never by date.
extension WatcherState {
    /// How long a Closed Posting is kept before it is purged.
    static let closedPostingLifetime: TimeInterval = 30 * 24 * 60 * 60

    /// Records one successful read of `source` and returns the New Postings it found.
    ///
    /// The first successful read that lists any Postings is the Source's Baseline: they are
    /// recorded as Read and none of them is new. (An empty first read is more likely a glitch
    /// than an empty board, and taking it as the Baseline would make everything new next time.)
    /// Afterwards an unseen ID is a New Posting, a Posting missing from the read becomes Closed,
    /// and a Closed Posting that comes back is reopened without being new. A New Posting that
    /// isn't a Match is recorded as Read, so if a filter change later makes it match it appears
    /// as Read (spec story 44).
    mutating func record(_ listed: [Posting], from source: Source, at now: Date) -> [PostingRecord] {
        let isBaseline = !baselinedSources.contains(source.id)
        if isBaseline, listed.isEmpty { return [] }
        baselinedSources.insert(source.id)

        var indexByPostingID: [String: Int] = [:]
        for (index, record) in postings.enumerated() where record.posting.sourceID == source.id {
            indexByPostingID[record.posting.postingID] = index
        }

        var listedIDs = Set<String>()
        var newPostings: [PostingRecord] = []
        for posting in listed {
            guard listedIDs.insert(posting.postingID).inserted else { continue }
            if let index = indexByPostingID[posting.postingID] {
                postings[index].posting = posting
                postings[index].closedAt = nil
            } else {
                let record = PostingRecord(
                    posting: posting, firstSeen: now, closedAt: nil, isRead: isBaseline || !isMatch(posting))
                postings.append(record)
                if !isBaseline {
                    newPostings.append(record)
                }
            }
        }

        for (postingID, index) in indexByPostingID where !listedIDs.contains(postingID) && postings[index].closedAt == nil {
            postings[index].closedAt = now
        }
        return newPostings
    }

    /// The Postings remembered for a Source, open or closed, by the Source's own ID for them.
    func knownPostings(of sourceID: SourceID) -> [String: Posting] {
        var known: [String: Posting] = [:]
        for record in postings where record.posting.sourceID == sourceID {
            known[record.posting.postingID] = record.posting
        }
        return known
    }

    /// Removes Closed Postings that closed at least `closedPostingLifetime` before `now`.
    mutating func purgeClosedPostings(at now: Date) {
        postings.removeAll { record in
            guard let closedAt = record.closedAt else { return false }
            return now.timeIntervalSince(closedAt) >= Self.closedPostingLifetime
        }
    }

    /// Whether a Posting is a Match under the current Role Filter and Location Filter.
    func isMatch(_ posting: Posting) -> Bool {
        roleFilter.accepts(title: posting.title) && locationFilter.accepts(posting)
    }

    /// Every remembered Match, newest first. Postings first seen together keep the order their
    /// Source listed them in.
    func matches() -> [Match] {
        postings.enumerated()
            .filter { isMatch($0.element.posting) }
            .sorted { lhs, rhs in
                lhs.element.firstSeen != rhs.element.firstSeen
                    ? lhs.element.firstSeen > rhs.element.firstSeen
                    : lhs.offset < rhs.offset
            }
            .map { Match($0.element) }
    }

    func sourceCounts() -> [SourceCount] {
        var open: [SourceID: Int] = [:]
        var matched: [SourceID: Int] = [:]
        for record in postings {
            let id = record.posting.sourceID
            if record.closedAt == nil { open[id, default: 0] += 1 }
            if isMatch(record.posting) { matched[id, default: 0] += 1 }
        }
        return sources.map { SourceCount(sourceID: $0.id, openPostings: open[$0.id] ?? 0, matches: matched[$0.id] ?? 0) }
    }
}

/// One Source's share of what job-watcher remembers.
public struct SourceCount: Sendable, Equatable {
    public let sourceID: SourceID
    /// Postings the Source listed when last read; Closed Postings aren't counted.
    public let openPostings: Int
    /// Matches from the Source in the list, open or closed, as `matches()` gives them.
    public let matches: Int
}
