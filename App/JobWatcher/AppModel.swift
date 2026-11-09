import AppKit
import Observation
import WatcherCore

/// Holds what the menu shows. It displays and delivers what Watcher core returns and makes no
/// decisions of its own.
@MainActor
@Observable
final class AppModel {
    private(set) var matches: [Match] = []
    private(set) var sourcesNotRead: [SourceReadFailure] = []
    private(set) var isChecking = false
    private(set) var lastCheckFinished: Date?
    /// Sources Check Now would read too soon, while the owner decides; nil otherwise.
    private(set) var fetchAllowanceWarning: [SourceWithinFetchAllowance]?
    /// Sources the last Check left unread because of their Fetch Allowance.
    private(set) var sourcesSkipped: [SourceWithinFetchAllowance] = []
    private(set) var dailyCheckTime: DailyCheckTime = .default
    /// When the Daily Check is next due, as Watcher core says.
    private(set) var nextDailyCheck: Date?
    /// Shown above the list when notifications are off (spec story 51).
    private(set) var notificationNote: NotificationNote?
    private(set) var launchAtLogin: LaunchAtLogin.Status = .off
    private(set) var errorMessage: String?
    private(set) var sources: [SourceRecord] = []
    /// Each Source's open Postings and Matches, by Source.
    private(set) var sourceCounts: [SourceID: SourceCount] = [:]
    /// Unread Matches, for the menu-bar icon.
    private(set) var unreadCount = 0
    /// The Source the list shows Matches from; nil for all of them.
    private(set) var sourceFilter: SourceID?
    private(set) var isAddingSource = false
    private(set) var addSourceMessage: String?
    private(set) var roleFilter: RoleFilter = .default
    private(set) var locationFilter: LocationFilter = .default
    let storeProblem: String?

    /// Bumped whenever a Check refreshes the list, so a slower launch-time load doesn't
    /// overwrite it with older data.
    private var listVersion = 0
    private let watcher: Watcher
    private let notifications: NotificationDelivery

    init(watcher: Watcher, notifications: NotificationDelivery, storeProblem: String?) {
        self.watcher = watcher
        self.notifications = notifications
        self.storeProblem = storeProblem
    }

    /// Shows what was remembered from earlier launches.
    func load() async {
        let version = listVersion
        do {
            let remembered = try await watcher.matches(of: sourceFilter)
            let finished = try await watcher.lastCheckFinished()
            let watched = try await watcher.sources()
            let roles = try await watcher.roleFilter()
            let filter = try await watcher.locationFilter()
            let time = try await watcher.dailyCheckTime()
            let next = try await watcher.nextDailyCheck()
            guard version == listVersion else { return }
            dailyCheckTime = time
            nextDailyCheck = next
            matches = remembered
            await refreshCounts()
            lastCheckFinished = finished
            sources = watched
            roleFilter = roles
            locationFilter = filter
            AppLog.info("Loaded \(remembered.count) remembered Matches")
        } catch {
            errorMessage = "Couldn't load saved Matches: \(error.localizedDescription)"
            AppLog.error("Loading Matches threw: \(error)")
        }
    }

    /// Check Now (spec stories 16–19): runs straight away unless some Sources were read less
    /// than their Fetch Allowance ago, in which case `fetchAllowanceWarning` names them and the
    /// owner chooses with `resolveFetchAllowanceWarning(_:)`.
    func checkNow() async {
        guard !isChecking else { return }
        do {
            let tooSoon = try await watcher.checkNowPreview()
            if tooSoon.isEmpty {
                await runCheck(named: "Check Now") { try await self.watcher.checkNow(.checkAnyway) }
            } else {
                fetchAllowanceWarning = tooSoon
                AppLog.info("Check Now would read too soon: \(tooSoon.map(\.source.name))")
            }
        } catch {
            errorMessage = "Check failed: \(error.localizedDescription)"
            AppLog.error("Check Now preview threw: \(error)")
        }
    }

    func resolveFetchAllowanceWarning(_ choice: FetchAllowanceChoice) async {
        fetchAllowanceWarning = nil
        AppLog.info("Check Now: \(choice == .skipThem ? "skipping" : "reading anyway") the Sources read too recently")
        await runCheck(named: "Check Now") { try await self.watcher.checkNow(choice) }
    }

    /// Runs the Daily Check if Watcher core says it is due; the scheduler calls this.
    func runDailyCheckIfDue(reason: String) async {
        guard !isChecking else { return }
        await runCheck(named: "Daily Check (\(reason))") { try await self.watcher.runDailyCheckIfDue() }
    }

    func setDailyCheckTime(_ time: DailyCheckTime) {
        guard time != dailyCheckTime else { return }
        dailyCheckTime = time
        Task {
            do {
                try await watcher.setDailyCheckTime(time)
                nextDailyCheck = try await watcher.nextDailyCheck()
                AppLog.info("Daily Check time set to \(time.hour):\(String(format: "%02d", time.minute)); next \(nextDailyCheck.map { "\($0)" } ?? "unknown")")
                onScheduleChange?()
            } catch {
                errorMessage = "Couldn't save the Daily Check time: \(error.localizedDescription)"
                AppLog.error("Saving the Daily Check time threw: \(error)")
            }
        }
    }

    /// Called when the next Daily Check moves, so the scheduler can re-arm its timer.
    var onScheduleChange: (() -> Void)?

    /// Runs one Check, delivers its notifications and shows what it found. `check` returns nil
    /// when there was nothing to do (a Daily Check that isn't due).
    private func runCheck(named name: String, _ check: @escaping () async throws -> CheckResult?) async {
        isChecking = true
        defer { isChecking = false }
        do {
            guard let result = try await check() else {
                nextDailyCheck = try await watcher.nextDailyCheck()
                return
            }
            // Deliver first: the Check is already saved, so its New Postings won't be new again.
            for notification in result.notifications {
                await notifications.deliver(notification)
            }
            listVersion += 1
            matches = try await watcher.matches(of: sourceFilter)
            await refreshCounts()
            sources = try await watcher.sources()
            sourcesNotRead = result.sourcesNotRead
            sourcesSkipped = result.sourcesSkipped
            lastCheckFinished = result.finishedAt
            nextDailyCheck = try await watcher.nextDailyCheck()
            errorMessage = nil
            AppLog.info("\(name) ran: \(result.newMatches.count) new Matches, \(matches.count) remembered, \(result.sourcesNotRead.count) Sources not read, skipped \(result.sourcesSkipped.map(\.source.name))")
            for failure in result.sourcesNotRead {
                AppLog.error(failure.message)
            }
            if !result.sourcesNowFailing.isEmpty {
                AppLog.error("Now failing: \(result.sourcesNowFailing.map(\.name))")
            }
        } catch {
            errorMessage = "Check failed: \(error.localizedDescription)"
            AppLog.error("\(name) threw: \(error)")
        }
        onScheduleChange?()
    }

    /// Adds the company board a pasted link points to; Watcher core reads it straight away.
    /// Returns whether it was added.
    func addSource(fromLink link: String) async -> Bool {
        isAddingSource = true
        defer { isAddingSource = false }
        addSourceMessage = nil
        do {
            let added = try await watcher.addSource(fromLink: link)
            listVersion += 1
            sources = try await watcher.sources()
            matches = try await watcher.matches(of: sourceFilter)
            await refreshCounts()
            if let failure = added.readFailure {
                addSourceMessage = "Added \(added.source.name), but \(failure.message.prefix(1).lowercased() + failure.message.dropFirst()). It will be read again on the next Check."
                AppLog.error("Added Source \(added.source.name) from \(link); first read failed: \(failure.message)")
            } else {
                addSourceMessage = "Added \(added.source.name)."
                AppLog.info("Added Source \(added.source.name) (\(added.source.kind.name)) from \(link)")
            }
            return true
        } catch let error as AddSourceError {
            addSourceMessage = error.message
            AppLog.info("Refused Source link \(link): \(error.message)")
            return false
        } catch {
            addSourceMessage = "Couldn't add the Source: \(error.localizedDescription)"
            AppLog.error("Adding a Source threw: \(error)")
            return false
        }
    }

    func removeSource(_ id: SourceID) {
        listVersion += 1
        if sourceFilter == id { sourceFilter = nil }
        Task {
            do {
                try await watcher.removeSource(id)
                sources = try await watcher.sources()
                matches = try await watcher.matches(of: sourceFilter)
                await refreshCounts()
                AppLog.info("Removed Source \(id.rawValue)")
            } catch {
                errorMessage = "Couldn't remove the Source: \(error.localizedDescription)"
                AppLog.error("Removing a Source threw: \(error)")
            }
        }
    }

    func setSource(_ id: SourceID, isOn: Bool) {
        Task {
            do {
                try await watcher.setSource(id, isOn: isOn)
                sources = try await watcher.sources()
                AppLog.info("Turned Source \(id.rawValue) \(isOn ? "on" : "off")")
            } catch {
                errorMessage = "Couldn't change the Source: \(error.localizedDescription)"
                AppLog.error("Turning a Source on or off threw: \(error)")
            }
        }
    }

    /// Saves new Role Filter keywords (Watcher core tidies them) and shows the Matches they give.
    func changeRoleFilter(to updated: RoleFilter) {
        guard updated != roleFilter else { return }
        roleFilter = updated
        listVersion += 1
        Task { await save(updated) }
    }

    private func save(_ filter: RoleFilter) async {
        do {
            try await watcher.setRoleFilter(filter)
            roleFilter = try await watcher.roleFilter()
            matches = try await watcher.matches(of: sourceFilter)
            await refreshCounts()
            AppLog.info("Role Filter set to include \(roleFilter.include), exclude \(roleFilter.exclude): \(matches.count) Matches")
        } catch {
            errorMessage = "Couldn't save the Role Filter: \(error.localizedDescription)"
            if let saved = try? await watcher.roleFilter() { roleFilter = saved }
            AppLog.error("Saving the Role Filter threw: \(error)")
        }
    }

    /// Applies a change to the Location Filter and shows the Matches it gives.
    func changeLocationFilter(_ change: (inout LocationFilter) -> Void) {
        var updated = locationFilter
        change(&updated)
        guard updated != locationFilter else { return }
        locationFilter = updated
        listVersion += 1
        Task { await save(updated) }
    }

    private func save(_ filter: LocationFilter) async {
        do {
            try await watcher.setLocationFilter(filter)
            matches = try await watcher.matches(of: sourceFilter)
            await refreshCounts()
            AppLog.info("Location Filter set to \(filter.option.rawValue), Home Region \(filter.homeRegion), no stated location \(filter.countsNoStatedLocation): \(matches.count) Matches")
        } catch {
            errorMessage = "Couldn't save the Location Filter: \(error.localizedDescription)"
            if let saved = try? await watcher.locationFilter() { locationFilter = saved }
            AppLog.error("Saving the Location Filter threw: \(error)")
        }
    }

    /// Open Postings across every Source.
    var totalOpenPostings: Int {
        sourceCounts.values.map(\.openPostings).reduce(0, +)
    }

    private func refreshCounts() async {
        do {
            sourceCounts = Dictionary(uniqueKeysWithValues: try await watcher.sourceCounts().map { ($0.sourceID, $0) })
            unreadCount = try await watcher.unreadCount()
        } catch {
            AppLog.error("Counting Postings threw: \(error)")
        }
    }

    /// Opening a Match's full text in the app marks it Read, as opening its link does.
    /// Asks for notification permission (macOS prompts only the first time) and, on first run
    /// only, registers job-watcher to launch at login.
    func setUpFirstRun() async {
        await notifications.requestPermission()
        await refreshNotificationPermission()
        do {
            if try await watcher.claimFirstRunLaunchAtLogin() {
                AppLog.info("First run: turning on launch at login")
                LaunchAtLogin.turn(on: true)
            }
        } catch {
            AppLog.error("Setting up launch at login threw: \(error)")
        }
        launchAtLogin = LaunchAtLogin.status
    }

    /// Re-reads what macOS says, since the owner can change both in System Settings.
    func refreshSystemSettings() async {
        await refreshNotificationPermission()
        launchAtLogin = LaunchAtLogin.status
    }

    func setLaunchAtLogin(_ on: Bool) {
        LaunchAtLogin.turn(on: on)
        launchAtLogin = LaunchAtLogin.status
    }

    private func refreshNotificationPermission() async {
        let permission = await notifications.permission()
        notificationNote = NotificationNote.forPermission(permission)
        AppLog.info("Notification permission: \(permission)")
    }

    func showedText(of match: Match) {
        AppLog.info("Showing the text of \(match.posting.url.absoluteString)")
        changeMatches("Marked Read") { try await $0.markRead([match.id]) }
    }

    func open(_ match: Match) {
        AppLog.info("Opening \(match.posting.url.absoluteString)")
        _ = NSWorkspace.shared.open(match.posting.url)
        changeMatches("Marked Read") { try await $0.markRead([match.id]) }
    }

    func setRead(_ match: Match, isRead: Bool) {
        changeMatches(isRead ? "Marked Read" : "Marked Unread") { watcher in
            if isRead {
                try await watcher.markRead([match.id])
            } else {
                try await watcher.markUnread([match.id])
            }
        }
    }

    func markAllRead() {
        let filter = sourceFilter
        changeMatches("Marked all Read") { try await $0.markAllRead(of: filter) }
    }

    func hide(_ match: Match) {
        AppLog.info("Hiding \(match.posting.url.absoluteString)")
        changeMatches("Hid a Match") { try await $0.hide(match.id) }
    }

    func filter(by sourceID: SourceID?) {
        guard sourceID != sourceFilter else { return }
        sourceFilter = sourceID
        changeMatches("Filtered by \(sourceID?.rawValue ?? "all Sources")") { _ in }
    }

    /// The name of the Source a Match came from.
    func sourceName(of match: Match) -> String {
        sources.first { $0.id == match.posting.sourceID }?.source.name ?? ""
    }

    /// Makes a change to the Matches in Watcher core, then shows the list and counts it gives.
    private func changeMatches(_ what: String, _ change: @escaping (Watcher) async throws -> Void) {
        listVersion += 1
        Task {
            do {
                try await change(watcher)
                matches = try await watcher.matches(of: sourceFilter)
                await refreshCounts()
                AppLog.info("\(what): \(matches.count) Matches shown, \(unreadCount) Unread")
            } catch {
                errorMessage = "Couldn't update the list: \(error.localizedDescription)"
                AppLog.error("\(what) threw: \(error)")
            }
        }
    }
}
