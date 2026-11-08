import Foundation
import Testing
import WatcherCore

@Suite("Check Now on Canonical's Greenhouse board")
struct CheckNowTests {
    @Test func readsCanonicalsBoardThroughTheTransport() async throws {
        let harness = Harness(canonical: .ok(GreenhouseResponse.body(titles: [])))

        _ = try await harness.watcher.checkNow()

        #expect(harness.transport.sent.map(\.url) == [canonicalBoardURL])
    }

    @Test func returnsPostingsThatPassTheRoleFilterAsMatches() async throws {
        let harness = Harness(canonical: .ok(GreenhouseResponse.body([
            .init(id: 101, title: "Senior Software Engineer - Ubuntu", location: "Home based - EMEA",
                  url: "https://canonical.com/careers/101"),
            .init(id: 102, title: "Account Executive, Public Sector"),
            .init(id: 103, title: "  Web Developer  ", location: nil),
        ])))

        let result = try await harness.watcher.checkNow()

        #expect(result.matches.map(\.posting.title) == ["Senior Software Engineer - Ubuntu", "Web Developer"])
        let first = try #require(result.matches.first)
        #expect(first.posting.postingID == "101")
        #expect(first.posting.company == "Canonical")
        #expect(first.posting.location == "Home based - EMEA")
        #expect(first.posting.url == URL(string: "https://canonical.com/careers/101"))
        #expect(result.matches.last?.posting.location == "")
        #expect(result.matches.last?.posting.companyAndLocation == "Canonical")
        #expect(result.sourcesNotRead.isEmpty)
    }

    @Test func oneMatchGetsItsOwnNotificationThatOpensThePosting() async throws {
        let harness = Harness(canonical: .ok(GreenhouseResponse.body([
            .init(id: 201, title: "Backend Engineer", location: "Home based - Africa",
                  url: "https://canonical.com/careers/201"),
            .init(id: 202, title: "Legal Counsel"),
        ])))

        let notification = try await harness.watcher.checkNow().notification

        #expect(notification == CheckNotification(
            title: "Backend Engineer",
            body: "Canonical · Home based - Africa",
            opens: .posting(URL(string: "https://canonical.com/careers/201")!)
        ))
    }

    @Test func severalMatchesGetOneSummaryThatOpensTheList() async throws {
        let harness = Harness(canonical: .ok(GreenhouseResponse.body(titles: [
            "Python Engineer", "Mobile Developer", "Site Reliability Engineer",
        ])))

        let notification = try await harness.watcher.checkNow().notification

        #expect(notification.title == "3 matching roles · 1 Source")
        #expect(notification.body == "Canonical")
        #expect(notification.opens == .matchesList)
    }

    @Test func noMatchesStillSummarisesTheCheck() async throws {
        let harness = Harness(canonical: .ok(GreenhouseResponse.body(titles: ["Office Manager"])))

        let result = try await harness.watcher.checkNow()

        #expect(result.matches.isEmpty)
        #expect(result.notification.title == "No matching roles")
        #expect(result.notification.body == "Checked 1 Source")
    }

    @Test("A Source that can't be read is reported, not thrown", arguments: [
        Reply.response(status: 503, body: Data()),
        Reply.noResponse,
        Reply.ok(Data("<html>Service unavailable</html>".utf8)),
        Reply.ok(Data(#"{"jobs": "not a list"}"#.utf8)),
    ])
    func unreadableSourceIsReported(reply: Reply) async throws {
        let harness = Harness(canonical: reply)

        let result = try await harness.watcher.checkNow()

        #expect(result.matches.isEmpty)
        #expect(result.sourcesNotRead.map(\.source.name) == ["Canonical"])
        #expect(result.notification.title == "No matching roles")
        #expect(result.notification.body == "Couldn't read Canonical")
    }

    @Test func failureNamesTheReason() async throws {
        let harness = Harness(canonical: .response(status: 503, body: Data()))

        let failure = try #require(try await harness.watcher.checkNow().sourcesNotRead.first)

        #expect(failure.reason == .status(503))
        #expect(failure.message == "Couldn't read Canonical (HTTP 503)")
    }

    @Test func remembersWhenTheLastCheckFinished() async throws {
        let store = FakeStore()
        let harness = Harness(canonical: .ok(GreenhouseResponse.body(titles: [])), store: store)
        #expect(try await harness.watcher.lastCheckFinished() == nil)
        harness.clock.advance(by: 60)

        let result = try await harness.watcher.checkNow()

        #expect(result.finishedAt == harness.clock.now())
        let relaunched = Watcher(transport: harness.transport, clock: harness.clock, store: store)
        #expect(try await relaunched.lastCheckFinished() == harness.clock.now())
    }
}
