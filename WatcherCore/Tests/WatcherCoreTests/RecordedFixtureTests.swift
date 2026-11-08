import Foundation
import Testing
import WatcherCore

/// Real responses recorded by the owner with `scripts/capture-fixtures.sh`.
@Suite("Recorded Source responses")
struct RecordedFixtureTests {
    @Test func canonicalsRecordedBoardYieldsMatches() async throws {
        let fixture = fixturesDirectory.appending(path: "greenhouse-canonical.json")
        guard let body = try? Data(contentsOf: fixture) else {
            Issue.record("Missing \(fixture.path). Run scripts/capture-fixtures.sh on the Mac to record it.")
            return
        }
        let recordedJobs = try #require(
            (try JSONSerialization.jsonObject(with: body) as? [String: Any])?["jobs"] as? [[String: Any]]
        )
        let recordedIDs = Set(recordedJobs.compactMap { ($0["id"] as? NSNumber)?.stringValue })
        let harness = Harness(canonical: .ok(body))

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.isEmpty)
        #expect(!result.matches.isEmpty)
        #expect(result.matches.count < recordedJobs.count, "the Role Filter should drop some of Canonical's roles")
        for match in result.matches {
            #expect(recordedIDs.contains(match.posting.postingID))
            #expect(match.posting.company == "Canonical")
            #expect(!match.posting.title.isEmpty)
            #expect(match.posting.url.scheme == "https")
        }
    }
}
