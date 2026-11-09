import AppKit
import Foundation

/// Wakes the app to ask Watcher core whether the Daily Check is due: at the time it is next due,
/// at launch, when the Mac wakes, and every 15 minutes as a fallback. Every decision about whether
/// to run is Watcher core's.
@MainActor
final class DailyCheckScheduler {
    private let model: AppModel
    private var timer: Timer?
    private let fallback = NSBackgroundActivityScheduler(identifier: "com.kennedyeruba.jobwatcher.daily-check")
    private var wakeObserver: NSObjectProtocol?

    init(model: AppModel) {
        self.model = model
    }

    func start() {
        model.onScheduleChange = { [weak self] in self?.armTimer() }

        // Network often isn't back the moment the Mac wakes, so wait a little.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(30))
                await self?.model.runDailyCheckIfDue(reason: "wake")
            }
        }

        // Energy-aware fallback, in case the timer is late or a wake is missed.
        fallback.repeats = true
        fallback.interval = 15 * 60
        fallback.tolerance = 5 * 60
        fallback.qualityOfService = .utility
        fallback.schedule { [weak self] completion in
            // Only asks the core; the Check itself runs on the main actor.
            completion(.finished)
            Task { @MainActor [weak self] in
                await self?.model.runDailyCheckIfDue(reason: "fallback")
            }
        }

        Task { await model.runDailyCheckIfDue(reason: "launch") }
    }

    /// Fires at the next Daily Check time. Timers don't fire during sleep; the wake observer
    /// covers that.
    private func armTimer() {
        timer?.invalidate()
        guard let next = model.nextDailyCheck else { return }
        let fire = max(next, Date().addingTimeInterval(1))
        let timer = Timer(fire: fire, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.model.runDailyCheckIfDue(reason: "timer") }
        }
        timer.tolerance = 30
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        AppLog.info("Next Daily Check at \(fire)")
    }
}
