import AppKit
import SwiftUI

@main
struct JobWatcherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("job-watcher", systemImage: "briefcase") {
            MenuContent(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppLog.info("job-watcher launched")
        NotificationDelivery.shared.becomeDelegate()
        Task { await NotificationDelivery.shared.requestPermission() }
    }
}
