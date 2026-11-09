import Foundation
import ServiceManagement

/// Registers job-watcher to open at login through `SMAppService.mainApp`. macOS asks the owner
/// to approve it, and the owner can also remove it in System Settings › Login Items, so the
/// switch in settings always shows the real status.
@MainActor
enum LaunchAtLogin {
    enum Status {
        case on
        /// Registered, waiting for the owner to approve it in System Settings.
        case awaitingApproval
        case off
    }

    static var status: Status {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .awaitingApproval
        default: .off
        }
    }

    static func turn(on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            AppLog.info("Launch at login turned \(on ? "on" : "off"): \(status)")
        } catch {
            AppLog.error("Turning launch at login \(on ? "on" : "off") failed: \(error.localizedDescription)")
        }
    }

    static func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
