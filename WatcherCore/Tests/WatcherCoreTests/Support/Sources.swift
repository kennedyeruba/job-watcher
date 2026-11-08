import Foundation
import WatcherCore

let canonicalBoardURL = URL(string: "https://boards-api.greenhouse.io/v1/boards/canonical/jobs")!

/// Directory of recorded Source responses, saved by `scripts/capture-fixtures.sh`.
let fixturesDirectory = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appending(path: "Fixtures")

/// Builds a Greenhouse Job Board API response in the documented shape, for hand-written cases.
enum GreenhouseResponse {
    struct Job {
        var id: Int
        var title: String
        var location: String? = "Home based - Worldwide"
        var url: String?
    }

    static func body(_ jobs: [Job]) -> Data {
        let list: [[String: Any]] = jobs.map { job in
            var entry: [String: Any] = [
                "id": job.id,
                "internal_job_id": job.id + 500_000,
                "title": job.title,
                "updated_at": "2026-11-01T10:00:00-04:00",
                "requisition_id": NSNull(),
                "absolute_url": job.url ?? "https://boards.greenhouse.io/canonical/jobs/\(job.id)",
                "language": "en",
                "metadata": NSNull(),
            ]
            if let location = job.location {
                entry["location"] = ["name": location]
            } else {
                entry["location"] = NSNull()
            }
            return entry
        }
        let response: [String: Any] = ["jobs": list, "meta": ["total": jobs.count]]
        return try! JSONSerialization.data(withJSONObject: response)
    }

    static func body(titles: [String]) -> Data {
        body(titles.enumerated().map { Job(id: 1000 + $0.offset, title: $0.element) })
    }
}

/// A Watcher wired to fakes, with Canonical's Greenhouse board answering `reply`.
struct Harness {
    let transport: FakeTransport
    let clock: FakeClock
    let store: FakeStore
    let watcher: Watcher

    init(canonical reply: Reply, store: FakeStore = FakeStore()) {
        transport = FakeTransport([canonicalBoardURL: reply])
        clock = FakeClock(Date(timeIntervalSince1970: 1_794_000_000))
        self.store = store
        watcher = Watcher(transport: transport, clock: clock, store: store)
    }

    init(canonicalLists jobs: [GreenhouseResponse.Job]) {
        self.init(canonical: .ok(GreenhouseResponse.body(jobs)))
    }

    /// From now on Canonical lists `jobs`.
    func canonicalLists(_ jobs: [GreenhouseResponse.Job]) {
        transport.answer(canonicalBoardURL, with: .ok(GreenhouseResponse.body(jobs)))
    }

    /// The same Watcher state seen by a freshly launched app.
    func relaunched() -> Watcher {
        Watcher(transport: transport, clock: clock, store: store)
    }
}

/// The titles of the Matches remembered after one Check of Canonical listing `titles`.
func matchedTitles(_ titles: [String]) async throws -> [String] {
    let harness = Harness(canonical: .ok(GreenhouseResponse.body(titles: titles)))
    _ = try await harness.watcher.checkNow()
    return try await harness.watcher.matches().map(\.posting.title)
}
