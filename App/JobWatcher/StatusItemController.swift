import AppKit
import Observation
import SwiftUI

/// The menu-bar icon and the popover that shows the list.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    /// When the popover last closed. A click on the icon first closes the transient popover on
    /// mouse-down, then calls the action on mouse-up; that click should leave it closed.
    private var lastClosed = Date.distantPast
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init()
        let hosting = NSHostingController(rootView: MenuContent(model: model))
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
        popover.behavior = .transient
        popover.delegate = self

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "briefcase", accessibilityDescription: "Job Watcher")
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.imagePosition = .imageLeading
        }
        showUnreadCount()
    }

    /// Shows the Unread count beside the icon (spec story 53), and again whenever it changes.
    private func showUnreadCount() {
        let count = withObservationTracking {
            model.unreadCount
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.showUnreadCount() }
        }
        statusItem.button?.title = count > 0 ? " \(count)" : ""
        statusItem.button?.setAccessibilityLabel(count > 0 ? "Job Watcher, \(count) Unread" : "Job Watcher")
    }

    /// Opens the list under the menu-bar icon.
    func showList() {
        guard let button = statusItem.button else { return }
        Task { await model.refreshSystemSettings() }
        NSApp.activate()
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        popover.contentViewController?.view.window?.makeKey()
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else if Date().timeIntervalSince(lastClosed) > 0.3 {
            showList()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        lastClosed = Date()
    }
}
