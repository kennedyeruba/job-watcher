import Foundation
import Testing
import WatcherCore

/// Real responses recorded by the owner with `scripts/capture-fixtures.sh`. The expected values
/// are pinned to the capture of 2026-11-08 (316 Postings); after re-capturing, update them.
@Suite("Recorded Source responses")
struct RecordedFixtureTests {
    @Test func canonicalsRecordedBoardYieldsTheExpectedMatches() async throws {
        let fixture = fixturesDirectory.appending(path: "greenhouse-canonical.json")
        guard let body = try? Data(contentsOf: fixture) else {
            Issue.record("Missing \(fixture.path). Run scripts/capture-fixtures.sh on the Mac to record it.")
            return
        }
        let harness = Harness(canonical: .ok(body))

        let result = try await harness.watcher.checkNow()
        let matches = try await harness.watcher.matches()

        #expect(result.sourcesNotRead.isEmpty)
        #expect(result.notifications.isEmpty, "the first Check is the Baseline")
        // 108 roles pass the Role Filter; the default Location Filter keeps the 87 open to EMEA,
        // Africa, Ghana or worldwide.
        #expect(matches.count == 87)
        #expect(Set(matches.map(\.posting.postingID)).count == 87)
        #expect(matches.allSatisfy { $0.isRead })

        let alliances = try #require(matches.first { $0.posting.postingID == "3433732" })
        #expect(alliances.posting.title == "Alliances Field Engineer")
        #expect(alliances.posting.company == "Canonical")
        #expect(alliances.posting.location == "Home based - Worldwide")
        #expect(alliances.posting.url == URL(string: "https://job-boards.greenhouse.io/canonical/jobs/3433732"))

        let matchedIDs = Set(matches.map(\.posting.postingID))
        #expect(!matchedIDs.contains("6448444"), "Associate Linux Support Engineer: excluded by 'support engineer'")
        #expect(!matchedIDs.contains("5569916"), "Accountant: no include term")
        #expect(!matchedIDs.contains("5798264"), "Business Services Team Manager: excluded by 'manager'")
        #expect(!matchedIDs.contains("4647417"), "Software Developer (Backend SaaS): Home Based - Americas only")
        #expect(!matchedIDs.contains("6994398"), "Embedded Linux Field Engineer: Home Based - APAC only")
        #expect(matchedIDs.contains("2969042"), "Distributed Systems Testing Software Engineer: Americas; EMEA")

        try await harness.watcher.setLocationFilter(
            LocationFilter(option: .anywhere, homeRegion: .default, countsNoStatedLocation: true))
        #expect(try await harness.watcher.matches().count == 108)
    }
}
