import AppKit
import SwiftUI
import WatcherCore

@main
struct JobWatcherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    // The menu-bar item and its list are AppKit (StatusItemController) so a notification click
    // can open the list; SwiftUI's MenuBarExtra can't be opened from code. A scene is still
    // required, and an empty Settings scene shows nothing.
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notifications: NotificationDelivery?
    private var statusItem: StatusItemController?
    private var dailyCheck: DailyCheckScheduler?

    // The notification delegate must be in place before launch finishes, so a click that
    // launched the app is still handled.
    func applicationWillFinishLaunching(_ notification: Notification) {
        let delivery = NotificationDelivery(openList: { [weak self] in self?.statusItem?.showList() })
        delivery.becomeDelegate()
        notifications = delivery
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppLog.info("job-watcher launched")
        guard let notifications else { return }

        var storeProblem: String?
        let store: any WatcherStore
        do {
            store = try SwiftDataStore.inApplicationSupport()
        } catch {
            AppLog.error("Couldn't open saved data: \(error)")
            storeProblem = "Couldn't open saved data, so nothing will be kept after quitting."
            store = MemoryStore()
        }

        let watcher = Watcher(transport: URLSessionTransport(), clock: SystemClock(), store: store)
        let model = AppModel(watcher: watcher, notifications: notifications, storeProblem: storeProblem)
        statusItem = StatusItemController(model: model)
        let scheduler = DailyCheckScheduler(model: model)
        dailyCheck = scheduler
        Task {
            await model.load()
            await notifications.requestPermission()
            scheduler.start()
        }
    }
}
