import Foundation
import Testing
import WatcherCore

private let supabaseURL = ashbyURL("supabase")
private let unavailable = Reply.response(status: 503, body: Data())

private extension Harness {
    func record(named name: String) async throws -> SourceRecord {
        try #require(try await watcher.sources().first { $0.source.name == name })
    }

    /// Runs a Check an hour after the last, so Fetch Allowances never get in the way.
    func checkLater() async throws -> CheckResult {
        clock.advance(by: 60 * 60)
        return try await watcher.checkNow()
    }
}

/// Spec stories 9–11 and ticket 09.
@Suite("Failing Sources")
struct FailingSourcesTests {
    @Test func twoFailedReadsInARowMakeAFailingSourceNotifiedOnce() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(supabaseURL, with: unavailable)

        let first = try await harness.checkLater()
        #expect(first.notifications.isEmpty, "one failure isn't failing")
        #expect(try await harness.record(named: "Supabase").isFailing == false)

        let second = try await harness.checkLater()
        #expect(second.sourcesNowFailing.map(\.name) == ["Supabase"])
        #expect(second.notifications == [CheckNotification(
            title: "Supabase is failing", body: "Couldn't read Supabase (HTTP 503), 2 Checks in a row.", opens: .matchesList)])
        #expect(try await harness.record(named: "Supabase").isFailing)

        let third = try await harness.checkLater()
        #expect(third.notifications.isEmpty, "no repeats while it stays failing")
        #expect(third.sourcesNowFailing.isEmpty)
        #expect(try await harness.record(named: "Supabase").isFailing)
        #expect(try await harness.relaunched().sources().first { $0.source.name == "Supabase" }?.isFailing == true)
    }

    @Test func aSuccessClearsItAndFailingAgainNotifiesAgain() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(supabaseURL, with: unavailable)
        _ = try await harness.checkLater()
        _ = try await harness.checkLater()

        harness.transport.answer(supabaseURL, with: emptyAshbyBoard)
        _ = try await harness.checkLater()
        #expect(try await harness.record(named: "Supabase").isFailing == false)

        harness.transport.answer(supabaseURL, with: unavailable)
        #expect(try await harness.checkLater().notifications.isEmpty)
        #expect(try await harness.checkLater().sourcesNowFailing.map(\.name) == ["Supabase"])
    }

    @Test func aSuccessInBetweenStartsTheCountAgain() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(supabaseURL, with: unavailable)
        _ = try await harness.checkLater()
        harness.transport.answer(supabaseURL, with: emptyAshbyBoard)
        _ = try await harness.checkLater()
        harness.transport.answer(supabaseURL, with: unavailable)

        let result = try await harness.checkLater()

        #expect(result.sourcesNowFailing.isEmpty)
        #expect(try await harness.record(named: "Supabase").isFailing == false)
    }

    @Test("Every kind of failed read counts", arguments: [
        Reply.response(status: 404, body: Data()),
        Reply.noResponse,
        Reply.ok(Data("<html>Maintenance</html>".utf8)),
    ])
    func everyKindOfFailureCounts(reply: Reply) async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(supabaseURL, with: reply)
        _ = try await harness.checkLater()

        #expect(try await harness.checkLater().sourcesNowFailing.map(\.name) == ["Supabase"])
    }

    @Test func aFailingSourceDoesntStopMatchesFromTheOthers() async throws {
        let harness = Harness(canonicalLists: [.init(id: 100, title: "Accountant", location: "EMEA")])
        harness.transport.answer(supabaseURL, with: unavailable)
        _ = try await harness.checkLater()
        harness.canonicalLists([
            .init(id: 100, title: "Accountant", location: "EMEA"),
            .init(id: 101, title: "Backend Engineer", location: "EMEA"),
        ])

        let result = try await harness.checkLater()

        #expect(result.newMatches.map { $0.posting.postingID } == ["101"])
        #expect(result.notifications.map(\.title) == ["Backend Engineer", "Supabase is failing"])
    }

    @Test func severalSourcesFailingAtOnceGetOneNotification() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(supabaseURL, with: unavailable)
        harness.transport.answer(ashbyURL("zapier"), with: unavailable)
        _ = try await harness.checkLater()

        let result = try await harness.checkLater()

        #expect(result.notifications == [CheckNotification(
            title: "2 Sources are failing", body: "Supabase, Zapier", opens: .matchesList)])
    }

    @Test func sourcesNotReadDontCount() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(remotiveURL, with: unavailable)
        _ = try await harness.checkLater()
        let zapier = try await harness.record(named: "Zapier")
        try await harness.watcher.setSource(zapier.id, isOn: false)
        harness.transport.answer(ashbyURL("zapier"), with: unavailable)

        // Within an hour Remotive's Fetch Allowance skips it, and Zapier is off.
        harness.clock.advance(by: 30 * 60)
        let result = try await harness.watcher.checkNow(.skipThem)

        #expect(result.sourcesNowFailing.isEmpty)
        #expect(try await harness.record(named: "Remotive").isFailing == false)
        #expect((try await harness.record(named: "Zapier").consecutiveFailures ?? 0) == 0)
    }

    @Test func aFailedFirstReadWhenAddingCounts() async throws {
        let harness = Harness(canonicalLists: [])
        let added = try await harness.watcher.addSource(fromLink: "https://boards.greenhouse.io/no-such-board")
        #expect(added.readFailure?.reason == .status(404))

        let result = try await harness.checkLater()

        #expect(result.sourcesNowFailing.map(\.name) == ["No Such Board"])
    }
}
