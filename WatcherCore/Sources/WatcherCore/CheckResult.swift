import Foundation

/// What one Check found, as plain data for the app shell to display and deliver.
public struct CheckResult: Sendable {
    /// Matches among this Check's New Postings.
    public let newMatches: [Match]
    /// The notifications to deliver, in order; empty when there is nothing to tell.
    public let notifications: [CheckNotification]
    public let sourcesNotRead: [SourceReadFailure]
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
