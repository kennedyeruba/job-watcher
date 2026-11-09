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

/// We Work Remotely's programming feeds, which one read of it sends.
let weWorkRemotelyURLs: [URL] = [
    "remote-full-stack-programming-jobs", "remote-back-end-programming-jobs",
    "remote-front-end-programming-jobs", "remote-programming-jobs", "remote-devops-sysadmin-jobs",
].map { URL(string: "https://weworkremotely.com/categories/\($0).rss")! }

let remoteOKURL = URL(string: "https://remoteok.com/api?tag=dev")!
let remotiveURL = URL(string: "https://remotive.com/api/remote-jobs?category=software-development")!
let jobicyURL = URL(string: "https://jobicy.com/api/jobs?industry=engineering&count=100")!

/// The 5 Himalayas search pages one read sends, for roles open to `country`.
func himalayasURLs(country: String = "Ghana") -> [URL] {
    (1...5).map { URL(string: "https://himalayas.app/jobs/api/search?q=engineer&country=\(country)&sort=recent&page=\($0)")! }
}

let hackerNewsUserURL = URL(string: "https://hacker-news.firebaseio.com/v0/user/whoishiring.json")!

func hackerNewsItemURL(_ id: Int) -> URL {
    URL(string: "https://hacker-news.firebaseio.com/v0/item/\(id).json")!
}

/// The "Who is hiring" story the harness's Hacker News Source finds, with no comments.
let emptyHiringStoryID = 40_000_001

/// The remote-jobs boards and Hacker News, seeded on first run (spec story 1): every URL one read
/// of each sends when Hacker News's thread has no comments.
let seededRemoteJobBoardURLs: [URL] = weWorkRemotelyURLs + [remoteOKURL, remotiveURL] + himalayasURLs() + [jobicyURL]
    + [hackerNewsUserURL, hackerNewsItemURL(emptyHiringStoryID)]

/// Every URL a Check of the seeded Sources sends.
let seededSourceURLs = seededBoardURLs + seededRemoteJobBoardURLs

/// How many Sources are seeded: 8 company boards, 5 remote-jobs boards and Hacker News.
let seededSourceCount = 14

/// An empty board in each Source kind's format.
let emptyGreenhouseBoard = Reply.ok(Data(#"{"jobs": [], "meta": {"total": 0}}"#.utf8))
let emptyAshbyBoard = Reply.ok(Data(#"{"apiVersion": "1", "jobs": []}"#.utf8))
let emptyRSSFeed = Reply.ok(Data(#"<?xml version="1.0" encoding="UTF-8"?><rss version="2.0"><channel><title>Empty</title></channel></rss>"#.utf8))
let emptyRemoteOKFeed = Reply.ok(Data(#"[{"last_updated": 1794153615, "legal": "API Terms of Service"}]"#.utf8))
let emptyJobsList = Reply.ok(Data(#"{"jobs": []}"#.utf8))

/// What each seeded Source answers when it lists nothing.
func emptyReply(for url: URL) -> Reply {
    switch url.host {
    case "api.ashbyhq.com": emptyAshbyBoard
    case "weworkremotely.com": emptyRSSFeed
    case "remoteok.com": emptyRemoteOKFeed
    case "remotive.com", "himalayas.app", "jobicy.com": emptyJobsList
    case "hacker-news.firebaseio.com":
        url == hackerNewsUserURL
            ? HackerNewsResponse.user(submitted: [emptyHiringStoryID])
            : HackerNewsResponse.story(id: emptyHiringStoryID, title: "Ask HN: Who is hiring? (November 2026)", comments: [])
    default: emptyGreenhouseBoard
    }
}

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

/// Tests read times of day in UTC, whatever the Mac's time zone.
let utcCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

/// A UTC date, as "2026-11-07 08:00".
func utc(_ text: String) -> Date {
    let formatter = DateFormatter()
    formatter.calendar = utcCalendar
    formatter.timeZone = utcCalendar.timeZone
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.date(from: text)!
}

/// A Watcher wired to fakes, with Canonical's Greenhouse board answering `reply` and the other
/// seeded Sources answering empty.
struct Harness {
    let transport: FakeTransport
    let clock: FakeClock
    let store: FakeStore
    let watcher: Watcher

    init(canonical reply: Reply, store: FakeStore = FakeStore()) {
        var replies: [URL: Reply] = [:]
        for url in seededSourceURLs {
            replies[url] = emptyReply(for: url)
        }
        replies[canonicalBoardURL] = reply
        transport = FakeTransport(replies)
        clock = FakeClock(Date(timeIntervalSince1970: 1_794_000_000))
        self.store = store
        watcher = Watcher(transport: transport, clock: clock, store: store, calendar: utcCalendar)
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
        Watcher(transport: transport, clock: clock, store: store, calendar: utcCalendar)
    }
}

/// The titles of the Matches remembered after one Check of Canonical listing `titles`.
func matchedTitles(_ titles: [String]) async throws -> [String] {
    let harness = Harness(canonical: .ok(GreenhouseResponse.body(titles: titles)))
    _ = try await harness.watcher.checkNow()
    return try await harness.watcher.matches().map(\.posting.title)
}

/// Hacker News Firebase API responses in the documented shape, for hand-written cases.
enum HackerNewsResponse {
    static func user(submitted: [Int]) -> Reply {
        json(["id": "whoishiring", "created": 1_301_000_000, "karma": 1, "submitted": submitted])
    }

    static func story(id: Int, title: String, comments: [Int]) -> Reply {
        json(["by": "whoishiring", "id": id, "kids": comments, "time": 1_793_000_000, "title": title, "type": "story"])
    }

    static func comment(id: Int, parent: Int, html: String) -> Reply {
        json(["by": "someone", "id": id, "parent": parent, "text": html, "time": 1_793_000_100, "type": "comment"])
    }

    static func deletedComment(id: Int, parent: Int) -> Reply {
        json(["deleted": true, "id": id, "parent": parent, "time": 1_793_000_100, "type": "comment"])
    }

    private static func json(_ object: [String: Any]) -> Reply {
        .ok(try! JSONSerialization.data(withJSONObject: object))
    }
}
