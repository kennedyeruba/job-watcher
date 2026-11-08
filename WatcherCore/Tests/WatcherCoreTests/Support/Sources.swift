import Foundation
import Testing
import WatcherCore

func greenhouseURL(_ token: String) -> URL {
    URL(string: "https://boards-api.greenhouse.io/v1/boards/\(token)/jobs")!
}

func leverURL(_ site: String) -> URL {
    URL(string: "https://api.lever.co/v0/postings/\(site)?mode=json")!
}

func ashbyURL(_ board: String) -> URL {
    URL(string: "https://api.ashbyhq.com/posting-api/job-board/\(board)")!
}

let canonicalBoardURL = greenhouseURL("canonical")

/// The recommended company boards seeded on first run (spec story 2).
let seededBoardURLs: [URL] = [
    canonicalBoardURL, ashbyURL("supabase"), ashbyURL("zapier"), ashbyURL("oyster"), ashbyURL("posthog"),
    greenhouseURL("automatticcareers"), greenhouseURL("wikimedia"), greenhouseURL("sourcegraph91"),
]

/// An empty board in each Source kind's format.
let emptyGreenhouseBoard = Reply.ok(Data(#"{"jobs": [], "meta": {"total": 0}}"#.utf8))
let emptyAshbyBoard = Reply.ok(Data(#"{"apiVersion": "1", "jobs": []}"#.utf8))

func fixture(_ name: String) throws -> Data {
    let url = fixturesDirectory.appending(path: name)
    guard let data = try? Data(contentsOf: url) else {
        Issue.record("Missing \(url.path). Run scripts/capture-fixtures.sh on the Mac to record it.")
        throw MissingFixture()
    }
    return data
}

struct MissingFixture: Error {}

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

/// A Watcher wired to fakes, with Canonical's Greenhouse board answering `reply` and the other
/// seeded boards answering empty.
struct Harness {
    let transport: FakeTransport
    let clock: FakeClock
    let store: FakeStore
    let watcher: Watcher

    init(canonical reply: Reply, store: FakeStore = FakeStore()) {
        var replies: [URL: Reply] = [:]
        for url in seededBoardURLs {
            replies[url] = url.host == "api.ashbyhq.com" ? emptyAshbyBoard : emptyGreenhouseBoard
        }
        replies[canonicalBoardURL] = reply
        transport = FakeTransport(replies)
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
