import Foundation

/// A notification for the app shell to deliver as it is.
public struct CheckNotification: Sendable, Equatable {
    public enum Destination: Sendable, Equatable {
        /// Clicking opens the Posting on its Source.
        case posting(URL)
        /// Clicking opens job-watcher's list.
        case matchesList
    }

    public let title: String
    public let body: String
    public let opens: Destination

    public init(title: String, body: String, opens: Destination) {
        self.title = title
        self.body = body
        self.opens = opens
    }

    /// A Source that has just become a Failing Source gets one notification, and several at once
    /// get one together (spec story 10). Clicking opens the list, which names them.
    static func forNowFailing(_ failures: [SourceReadFailure]) -> [CheckNotification] {
        switch failures.count {
        case 0:
            return []
        case 1:
            let failure = failures[0]
            return [CheckNotification(
                title: "\(failure.source.name) is failing",
                body: "\(failure.message), \(SourceRecord.failuresToFail) Checks in a row.",
                opens: .matchesList)]
        default:
            return [CheckNotification(
                title: "\(failures.count) Sources are failing",
                body: failures.map(\.source.name).joined(separator: ", "),
                opens: .matchesList)]
        }
    }

    /// Exactly one new Match gets its own notification, two or more get one summary, and none
    /// gets no notification (spec stories 46–50).
    static func forNewMatches(_ newMatches: [Match], sourceNames: [String]) -> [CheckNotification] {
        switch newMatches.count {
        case 0:
            return []
        case 1:
            let posting = newMatches[0].posting
            return [CheckNotification(title: posting.title, body: posting.companyAndLocation, opens: .posting(posting.url))]
        default:
            let title = "\(newMatches.count) new roles · \(sourceNames.count) Source\(sourceNames.count == 1 ? "" : "s")"
            return [CheckNotification(title: title, body: sourceNames.joined(separator: ", "), opens: .matchesList)]
        }
    }
}
