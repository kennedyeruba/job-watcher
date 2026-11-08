import Foundation
import Testing
import WatcherCore

@Suite("Check Now on Canonical's Greenhouse board")
struct CheckNowTests {
    @Test func readsCanonicalsBoardThroughTheTransport() async throws {
        let harness = Harness(canonicalLists: [])

        _ = try await harness.watcher.checkNow()

        #expect(harness.transport.sent.map(\.url).contains(canonicalBoardURL))
    }

    @Test func remembersPostingsThatPassTheRoleFilterAsMatches() async throws {
        let harness = Harness(canonicalLists: [
            .init(id: 101, title: "Senior Software Engineer - Ubuntu", location: "Home based - EMEA",
                  url: "https://canonical.com/careers/101"),
            .init(id: 102, title: "Account Executive, Public Sector"),
            .init(id: 103, title: "  Web Developer  ", location: nil),
        ])

        _ = try await harness.watcher.checkNow()
        let matches = try await harness.watcher.matches()

        #expect(matches.map(\.posting.title) == ["Senior Software Engineer - Ubuntu", "Web Developer"])
        let first = try #require(matches.first)
        #expect(first.posting.postingID == "101")
        #expect(first.posting.company == "Canonical")
        #expect(first.posting.location == "Home based - EMEA")
        #expect(first.posting.url == URL(string: "https://canonical.com/careers/101"))
        #expect(first.firstSeen == harness.clock.now())
        #expect(matches.last?.posting.location == "")
        #expect(matches.last?.posting.companyAndLocation == "Canonical")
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

        #expect(result.newMatches.isEmpty)
        #expect(result.notifications.isEmpty)
        #expect(result.sourcesNotRead.map(\.source.name) == ["Canonical"])
        #expect(try await harness.watcher.matches().isEmpty)
    }

    @Test func failureNamesTheReason() async throws {
        let harness = Harness(canonical: .response(status: 503, body: Data()))

        let failure = try #require(try await harness.watcher.checkNow().sourcesNotRead.first)

        #expect(failure.reason == .status(503))
        #expect(failure.message == "Couldn't read Canonical (HTTP 503)")
    }

    @Test func remembersWhenTheLastCheckFinished() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.watcher.lastCheckFinished() == nil)
        harness.clock.advance(by: 60)

        let result = try await harness.watcher.checkNow()

        #expect(result.finishedAt == harness.clock.now())
        #expect(try await harness.relaunched().lastCheckFinished() == harness.clock.now())
    }
}
