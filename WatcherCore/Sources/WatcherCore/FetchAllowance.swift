import Foundation

/// How often a Source permits being read, as stated by that Source.
public struct FetchAllowance: Hashable, Sendable {
    /// The shortest time the Source allows between two reads.
    public let interval: TimeInterval

    static func oncePer(hours: Int) -> FetchAllowance {
        FetchAllowance(interval: TimeInterval(hours) * 60 * 60)
    }

    /// "once an hour", "once every 6 hours".
    public var description: String {
        let hours = Int((interval / 3600).rounded())
        return hours == 1 ? "once an hour" : "once every \(hours) hours"
    }
}

/// What to do with Sources a Check would read sooner than their Fetch Allowance permits.
public enum FetchAllowanceChoice: Sendable {
    /// Leave them unread this time (Check Now's default; Daily Checks always do).
    case skipThem
    /// Read them anyway.
    case checkAnyway
}

/// A Source that would be read sooner than its Fetch Allowance permits.
public struct SourceWithinFetchAllowance: Sendable, Equatable {
    public let source: Source
    /// When it was last read, successfully or not.
    public let lastRead: Date
    /// When reading it again is within its Fetch Allowance.
    public let readableAt: Date
}

extension WatcherState {
    /// The Sources that are on and were read less than their Fetch Allowance ago, in Source order.
    func sourcesWithinFetchAllowance(at now: Date) -> [SourceWithinFetchAllowance] {
        sources.compactMap { record in
            guard record.isOn, let allowance = record.source.kind.fetchAllowance, let lastRead = record.lastRead
            else { return nil }
            let readableAt = lastRead.addingTimeInterval(allowance.interval)
            return readableAt > now ? SourceWithinFetchAllowance(source: record.source, lastRead: lastRead, readableAt: readableAt) : nil
        }
    }
}
