import Foundation

/// What one Check found, as plain data for the app shell to display and deliver.
public struct CheckResult: Sendable {
    public let matches: [Match]
    public let sourcesNotRead: [SourceReadFailure]
    /// The one notification summarising this Check.
    public let notification: CheckNotification
    public let finishedAt: Date
}

/// A Source that could not be read during a Check.
public struct SourceReadFailure: Error, Sendable, Equatable {
    public enum Reason: Sendable, Equatable {
        case transport(String)
        case status(Int)
        case unreadable
    }

    public let source: Source
    public let reason: Reason

    public var message: String {
        let why = switch reason {
        case .transport(let description): "network error: \(description)"
        case .status(let status): "HTTP \(status)"
        case .unreadable: "unreadable response"
        }
        return "Couldn't read \(source.name) (\(why))"
    }
}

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

    /// One Match gets its own notification; anything else gets a summary.
    static func summarising(
        matches: [Match],
        matchedSourceNames: [String],
        notReadSourceNames: [String],
        sourcesChecked: Int
    ) -> CheckNotification {
        if matches.count == 1, notReadSourceNames.isEmpty, let match = matches.first {
            return CheckNotification(title: match.posting.title, body: match.posting.companyAndLocation, opens: .posting(match.posting.url))
        }

        let title = matches.isEmpty
            ? "No matching roles"
            : "\(counted(matches.count, "matching role")) · \(counted(matchedSourceNames.count, "Source"))"

        var lines: [String] = []
        if !matchedSourceNames.isEmpty {
            lines.append(matchedSourceNames.joined(separator: ", "))
        }
        if !notReadSourceNames.isEmpty {
            lines.append("Couldn't read \(notReadSourceNames.joined(separator: ", "))")
        }
        if lines.isEmpty {
            lines.append("Checked \(counted(sourcesChecked, "Source"))")
        }
        return CheckNotification(title: title, body: lines.joined(separator: "\n"), opens: .matchesList)
    }

    private static func counted(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }
}
