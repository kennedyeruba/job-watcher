import Foundation

/// The owner's chosen time of day for the Daily Check, in the Mac's time zone.
public struct DailyCheckTime: Codable, Sendable, Hashable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    /// Spec story 13.
    public static let `default` = DailyCheckTime(hour: 8, minute: 0)
}

/// When the Daily Check is due (spec stories 13–15): at the chosen time on the day after the last
/// one, or as soon as possible after that if the Mac slept through it. So there is never more
/// than one a day, and a catch-up early in the morning counts as that day's.
extension WatcherState {
    func isDailyCheckDue(at now: Date, calendar: Calendar) -> Bool {
        guard let due = nextDailyCheckTime(calendar: calendar) else { return true }
        return now >= due
    }

    /// `now` when the Daily Check is due, otherwise when it next will be.
    func nextDailyCheck(after now: Date, calendar: Calendar) -> Date {
        guard let due = nextDailyCheckTime(calendar: calendar), due > now else { return now }
        return due
    }

    /// The chosen time on the day after the last Daily Check; nil before the first one, which is
    /// due straight away.
    private func nextDailyCheckTime(calendar: Calendar) -> Date? {
        guard let lastDailyCheck,
              let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: lastDailyCheck))
        else { return nil }
        return calendar.date(bySettingHour: dailyCheckTime.hour, minute: dailyCheckTime.minute, second: 0, of: nextDay)
            ?? nextDay
    }
}
