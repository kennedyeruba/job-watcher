import Foundation
import Testing
import WatcherCore

private let backend = GreenhouseResponse.Job(
    id: 101, title: "Backend Engineer", location: "Home based - EMEA", url: "https://canonical.com/careers/101")
private let frontend = GreenhouseResponse.Job(
    id: 102, title: "Frontend Engineer", location: "Home based - Africa", url: "https://canonical.com/careers/102")
private let python = GreenhouseResponse.Job(id: 103, title: "Python Engineer")
private let mobile = GreenhouseResponse.Job(id: 104, title: "Mobile Developer")
private let sre = GreenhouseResponse.Job(id: 105, title: "Site Reliability Engineer")
private let accountant = GreenhouseResponse.Job(id: 106, title: "Accountant")

/// Spec stories 23–29 and 46–50, and ticket 02's tests.
@Suite("Remembering what's new")
struct RememberingTests {
    // MARK: Baseline

    @Test func firstCheckOfASourceRecordsABaselineWithoutNotifying() async throws {
        let harness = Harness(canonicalLists: [backend, frontend, accountant])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.isEmpty)
        #expect(result.notifications.isEmpty)
        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.title) == ["Backend Engineer", "Frontend Engineer"])
        #expect(matches.allSatisfy { $0.isRead && !$0.isClosed })
    }

    @Test func aFailedFirstReadLeavesTheBaselineForTheNextSuccessfulRead() async throws {
        let harness = Harness(canonical: .response(status: 503, body: Data()))
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, frontend])

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications.isEmpty)
        #expect(try await harness.watcher.matches().allSatisfy { $0.isRead })
    }

    @Test func anEmptyFirstReadIsNotTheBaseline() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, frontend])

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications.isEmpty)
        #expect(try await harness.watcher.matches().allSatisfy { $0.isRead })
    }

    // MARK: Notifications

    @Test func oneNewMatchGetsItsOwnNotificationThatOpensThePosting() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(by: 3600)
        harness.canonicalLists([backend, frontend])

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications == [CheckNotification(
            title: "Frontend Engineer",
            body: "Canonical · Home based - Africa",
            opens: .posting(URL(string: "https://canonical.com/careers/102")!)
        )])
        #expect(result.newMatches.map(\.posting.postingID) == ["102"])
        let newest = try #require(try await harness.watcher.matches().first)
        #expect(newest.posting.postingID == "102")
        #expect(!newest.isRead)
        #expect(newest.firstSeen == harness.clock.now())
    }

    @Test func threeNewMatchesGetOneSummaryThatOpensTheList() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, python, mobile, sre, accountant])

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications == [CheckNotification(
            title: "3 new roles · 1 Source", body: "Canonical", opens: .matchesList)])
        #expect(result.newMatches.map(\.posting.title) == ["Python Engineer", "Mobile Developer", "Site Reliability Engineer"])
    }

    @Test func noNewPostingsSendsNoNotification() async throws {
        let harness = Harness(canonicalLists: [backend, frontend])
        _ = try await harness.watcher.checkNow()

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.isEmpty)
        #expect(result.notifications.isEmpty)
    }

    @Test func aNewPostingThatIsNotAMatchSendsNoNotification() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, accountant])

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications.isEmpty)
    }

    @Test func aRepostedRoleWithANewIDIsANewPosting() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        let repost = GreenhouseResponse.Job(id: 201, title: backend.title, location: backend.location)
        harness.canonicalLists([repost])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.map(\.posting.postingID) == ["201"])
        #expect(result.notifications.count == 1)
        let original = try #require(try await harness.watcher.matches().first { $0.posting.postingID == "101" })
        #expect(original.isClosed)
    }

    // MARK: Closed Postings

    @Test func aPostingThatDisappearsBecomesClosedAndStaysListed() async throws {
        let harness = Harness(canonicalLists: [backend, frontend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend])

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications.isEmpty)
        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.postingID) == ["101", "102"])
        #expect(matches.map(\.isClosed) == [false, true])
    }

    @Test func aClosedPostingThatReappearsReopensWithoutNotifying() async throws {
        let harness = Harness(canonicalLists: [backend, frontend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, frontend])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.isEmpty)
        #expect(result.notifications.isEmpty)
        #expect(try await harness.watcher.matches().allSatisfy { !$0.isClosed })
    }

    @Test func aClosedPostingIsPurged30DaysAfterItCloses() async throws {
        let harness = Harness(canonicalLists: [backend, frontend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend])
        _ = try await harness.watcher.checkNow() // frontend closes now

        harness.clock.advance(days: 29)
        _ = try await harness.watcher.checkNow()
        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["101", "102"])

        harness.clock.advance(days: 1)
        _ = try await harness.watcher.checkNow()
        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["101"])
    }

    @Test func aPurgedPostingThatReturnsIsNew() async throws {
        let harness = Harness(canonicalLists: [backend, frontend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(days: 30)
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, frontend])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.map(\.posting.postingID) == ["102"])
    }

    @Test func aFailedReadClosesNothing() async throws {
        let harness = Harness(canonicalLists: [backend, frontend])
        _ = try await harness.watcher.checkNow()
        harness.transport.answer(canonicalBoardURL, with: .response(status: 503, body: Data()))

        _ = try await harness.watcher.checkNow()

        #expect(try await harness.watcher.matches().allSatisfy { !$0.isClosed })
    }

    // MARK: Across restarts

    @Test func whatWasSeenSurvivesARelaunch() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(by: 3600)
        harness.canonicalLists([backend, frontend])
        _ = try await harness.watcher.checkNow()

        let relaunched = harness.relaunched()

        #expect(try await relaunched.matches().map(\.posting.postingID) == ["102", "101"])
        #expect(try await relaunched.checkNow().notifications.isEmpty)
    }
}
