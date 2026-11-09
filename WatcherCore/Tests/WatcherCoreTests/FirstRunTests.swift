import Foundation
import Testing
import WatcherCore

/// Spec stories 51 and 60–61, and ticket 11's decisions.
@Suite("First run")
struct FirstRunTests {
    @Test func launchAtLoginIsSetUpOnFirstRunOnly() async throws {
        let harness = Harness(canonicalLists: [])

        #expect(try await harness.watcher.claimFirstRunLaunchAtLogin())
        #expect(try await harness.watcher.claimFirstRunLaunchAtLogin() == false)
        #expect(try await harness.relaunched().claimFirstRunLaunchAtLogin() == false,
                "turning it off later in settings stands after a relaunch")
    }

    @Test func aStoreFromBeforeTicket11SetsItUpOnce() async throws {
        let earlier = Harness(canonicalLists: [])
        _ = try await earlier.watcher.checkNow()
        var old = try await earlier.store.load()
        old.hasSetUpLaunchAtLogin = false
        try await earlier.store.save(old)

        #expect(try await earlier.relaunched().claimFirstRunLaunchAtLogin())
        #expect(try await earlier.relaunched().claimFirstRunLaunchAtLogin() == false)
    }

    @Test func declinedNotificationsShowANote() {
        let note = NotificationNote.forPermission(.denied)

        #expect(note?.text.contains("Notifications are off") == true)
        #expect(note?.text.contains("System Settings") == true)
    }

    @Test("Allowed or not-yet-asked notifications show no note", arguments: [
        NotificationPermission.allowed, .notAsked,
    ])
    func noNoteOtherwise(permission: NotificationPermission) {
        #expect(NotificationNote.forPermission(permission) == nil)
    }
}
