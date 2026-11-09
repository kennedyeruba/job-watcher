import Foundation
import Testing
import WatcherCore

private extension Harness {
    /// Moves the clock to `time` (UTC) and runs the Daily Check if it is due; true when it ran.
    func dailyCheck(at time: String) async throws -> Bool {
        clock.set(to: utc(time))
        return try await watcher.runDailyCheckIfDue() != nil
    }
}

/// Spec stories 13–15 and ticket 08: when the Daily Check is due.
@Suite("Daily Check")
struct DailyCheckTests {
    @Test func theFirstDailyCheckIsDueStraightAway() async throws {
        let harness = Harness(canonicalLists: [])

        #expect(try await harness.dailyCheck(at: "2026-11-07 06:00"))
        #expect(try await harness.dailyCheck(at: "2026-11-07 06:01") == false)
    }

    @Test func itIsDueAtTheChosenTimeAndNotTwiceInOneDay() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.dailyCheck(at: "2026-11-07 09:00"))

        #expect(try await harness.dailyCheck(at: "2026-11-08 07:59") == false)
        #expect(try await harness.dailyCheck(at: "2026-11-08 08:00"))
        #expect(try await harness.dailyCheck(at: "2026-11-08 08:01") == false)
        #expect(try await harness.dailyCheck(at: "2026-11-08 23:59") == false)
        #expect(try await harness.dailyCheck(at: "2026-11-09 08:00"))
    }

    @Test func aMissedDailyCheckRunsAtTheNextChance() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.dailyCheck(at: "2026-11-07 08:00"))

        // Asleep from the evening of the 7th until 10:30 on the 9th.
        #expect(try await harness.dailyCheck(at: "2026-11-09 10:30"))
        #expect(try await harness.dailyCheck(at: "2026-11-09 18:00") == false)
    }

    @Test func aCatchUpEarlyInTheDayIsThatDaysDailyCheck() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.dailyCheck(at: "2026-11-07 08:00"))

        // The 8th was missed; waking at 06:00 on the 9th catches up, and counts for the 9th.
        #expect(try await harness.dailyCheck(at: "2026-11-09 06:00"))
        #expect(try await harness.dailyCheck(at: "2026-11-09 08:00") == false)
        #expect(try await harness.watcher.nextDailyCheck() == utc("2026-11-10 08:00"))
        #expect(try await harness.dailyCheck(at: "2026-11-10 08:00"))
    }

    @Test func theNextDailyCheckIsNowWhenDueAndOtherwiseTheChosenTime() async throws {
        let harness = Harness(canonicalLists: [])
        harness.clock.set(to: utc("2026-11-07 06:00"))
        #expect(try await harness.watcher.nextDailyCheck() == utc("2026-11-07 06:00"))

        #expect(try await harness.dailyCheck(at: "2026-11-07 09:00"))

        #expect(try await harness.watcher.nextDailyCheck() == utc("2026-11-08 08:00"))
        #expect(try await harness.relaunched().nextDailyCheck() == utc("2026-11-08 08:00"))
    }

    @Test func theChosenTimeCanBeChanged() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.watcher.dailyCheckTime() == .default)
        #expect(try await harness.dailyCheck(at: "2026-11-07 07:00"))

        try await harness.watcher.setDailyCheckTime(DailyCheckTime(hour: 18, minute: 30))

        #expect(try await harness.relaunched().dailyCheckTime() == DailyCheckTime(hour: 18, minute: 30))
        #expect(try await harness.watcher.nextDailyCheck() == utc("2026-11-08 18:30"), "the 7th already had its Daily Check")
        #expect(try await harness.dailyCheck(at: "2026-11-08 08:00") == false)
        #expect(try await harness.dailyCheck(at: "2026-11-08 18:30"))
    }

    @Test func checkNowIsNotTheDailyCheck() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.dailyCheck(at: "2026-11-07 08:00"))
        harness.clock.set(to: utc("2026-11-08 07:00"))
        _ = try await harness.watcher.checkNow()

        #expect(try await harness.dailyCheck(at: "2026-11-08 08:00"))
    }

    @Test func aDailyCheckThatIsntDueReadsNothing() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.dailyCheck(at: "2026-11-07 08:00"))
        let sentBefore = harness.transport.sent.count

        #expect(try await harness.dailyCheck(at: "2026-11-07 12:00") == false)

        #expect(harness.transport.sent.count == sentBefore)
    }

    @Test func aDailyCheckFindsNewMatchesLikeCheckNow() async throws {
        let harness = Harness(canonicalLists: [.init(id: 101, title: "Backend Engineer", location: "EMEA")])
        #expect(try await harness.dailyCheck(at: "2026-11-07 08:00"))
        harness.canonicalLists([
            .init(id: 101, title: "Backend Engineer", location: "EMEA"),
            .init(id: 102, title: "Frontend Engineer", location: "Worldwide"),
        ])
        harness.clock.set(to: utc("2026-11-08 08:00"))

        let result = try #require(try await harness.watcher.runDailyCheckIfDue())

        #expect(result.newMatches.map { $0.posting.postingID } == ["102"])
        #expect(result.notifications.count == 1)
    }

    @Test func aDailyCheckSkipsSourcesReadTooRecently() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.dailyCheck(at: "2026-11-07 08:00"))
        harness.clock.set(to: utc("2026-11-08 06:30"))
        _ = try await harness.watcher.checkNow()
        harness.clock.set(to: utc("2026-11-08 08:00"))
        let sentBefore = harness.transport.sent.count

        let result = try #require(try await harness.watcher.runDailyCheckIfDue())

        let sent = harness.transport.sent.dropFirst(sentBefore).map(\.url)
        #expect(!sent.contains(remotiveURL), "read at 06:30; Remotive allows once every 6 hours")
        #expect(sent.contains(jobicyURL), "read at 06:30; Jobicy allows once an hour")
        #expect(result.sourcesSkipped.map { $0.source.name } == ["Remotive"])
        #expect(result.sourcesSkipped.first?.readableAt == utc("2026-11-08 12:30"))
    }
}

/// Spec stories 16–19 and ticket 08: Check Now and Fetch Allowances.
@Suite("Check Now and Fetch Allowances")
struct FetchAllowanceTests {
    @Test func thePreviewListsSourcesReadSoonerThanTheirFetchAllowancePermits() async throws {
        let harness = Harness(canonicalLists: [])
        harness.clock.set(to: utc("2026-11-08 09:00"))
        #expect(try await harness.watcher.checkNowPreview().isEmpty, "nothing read yet")
        _ = try await harness.watcher.checkNow()

        harness.clock.set(to: utc("2026-11-08 09:59"))
        let soon = try await harness.watcher.checkNowPreview()
        #expect(soon.map { $0.source.name } == ["Remotive", "Jobicy"])
        #expect(soon.map { $0.lastRead } == [utc("2026-11-08 09:00"), utc("2026-11-08 09:00")])
        #expect(soon.map { $0.readableAt } == [utc("2026-11-08 15:00"), utc("2026-11-08 10:00")])

        harness.clock.set(to: utc("2026-11-08 10:00"))
        #expect(try await harness.watcher.checkNowPreview().map { $0.source.name } == ["Remotive"])

        harness.clock.set(to: utc("2026-11-08 15:00"))
        #expect(try await harness.watcher.checkNowPreview().isEmpty)
    }

    @Test func aFailedReadCountsAgainstTheFetchAllowance() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(remotiveURL, with: .response(status: 503, body: Data()))
        let result = try await harness.watcher.checkNow()
        #expect(result.sourcesNotRead.map { $0.source.name } == ["Remotive"])

        #expect(try await harness.watcher.checkNowPreview().map { $0.source.name } == ["Remotive", "Jobicy"])
    }

    @Test func aTurnedOffSourceIsntInThePreview() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.checkNow()
        let remotive = try #require(try await harness.watcher.sources().first { $0.source.kind == .remotive })

        try await harness.watcher.setSource(remotive.id, isOn: false)

        #expect(try await harness.watcher.checkNowPreview().map { $0.source.name } == ["Jobicy"])
    }

    @Test func skipThemLeavesThoseSourcesUnread() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(by: 30 * 60)
        let sentBefore = harness.transport.sent.count

        let result = try await harness.watcher.checkNow(.skipThem)

        let sent = harness.transport.sent.dropFirst(sentBefore).map(\.url)
        #expect(!sent.contains(remotiveURL))
        #expect(!sent.contains(jobicyURL))
        #expect(sent.contains(canonicalBoardURL))
        #expect(result.sourcesSkipped.map { $0.source.name } == ["Remotive", "Jobicy"])
        #expect(try await harness.watcher.checkNowPreview().map { $0.lastRead }.allSatisfy { $0 < harness.clock.now() },
                "a skipped Source's last read stays as it was")
    }

    @Test func checkAnywayReadsThem() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(by: 30 * 60)
        let sentBefore = harness.transport.sent.count

        let result = try await harness.watcher.checkNow(.checkAnyway)

        let sent = harness.transport.sent.dropFirst(sentBefore).map(\.url)
        #expect(sent.contains(remotiveURL))
        #expect(sent.contains(jobicyURL))
        #expect(result.sourcesSkipped.isEmpty)
        #expect(try await harness.watcher.checkNowPreview().map { $0.lastRead }.allSatisfy { $0 == harness.clock.now() })
    }

    @Test func addingASourceCountsAsARead() async throws {
        let harness = Harness(canonicalLists: [])
        let jobicy = try #require(try await harness.watcher.sources().first { $0.source.kind == .jobicy })
        try await harness.watcher.removeSource(jobicy.id)

        _ = try await harness.watcher.addSource(fromLink: "https://jobicy.com/jobs")

        #expect(try await harness.watcher.checkNowPreview().map { $0.source.name } == ["Jobicy"])
    }
}
