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
