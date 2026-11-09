import Foundation
import Synchronization
import WatcherCore

/// What the fake transport answers for one URL.
enum Reply: Sendable {
    case response(status: Int, body: Data)
    case noResponse

    static func ok(_ body: Data) -> Reply { .response(status: 200, body: body) }
}

struct NoResponseError: Error {}

/// Answers each request from a table that tests can change between Checks, and records what
/// was sent. Unknown URLs get a 404.
final class FakeTransport: HTTPTransport {
    private let replies: Mutex<[URL: Reply]>
    private let sentRequests = Mutex<[HTTPRequest]>([])

    init(_ replies: [URL: Reply]) {
        self.replies = Mutex(replies)
    }

    var sent: [HTTPRequest] { sentRequests.withLock { $0 } }

    func answer(_ url: URL, with reply: Reply) {
        replies.withLock { $0[url] = reply }
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        sentRequests.withLock { $0.append(request) }
        switch replies.withLock({ $0[request.url] }) {
        case .response(let status, let body):
            return HTTPResponse(status: status, body: body)
        case .noResponse:
            throw NoResponseError()
        case nil:
            return HTTPResponse(status: 404, body: Data())
        }
    }
}

final class FakeClock: WallClock {
    private let current: Mutex<Date>

    init(_ date: Date) {
        current = Mutex(date)
    }

    func now() -> Date { current.withLock { $0 } }

    func advance(by interval: TimeInterval) {
        current.withLock { $0 += interval }
    }

    func set(to date: Date) {
        current.withLock { $0 = date }
    }

    func advance(days: Double) {
        advance(by: days * 24 * 60 * 60)
    }
}

/// Keeps the state in memory, as a JSON round trip so nothing survives that a real store
/// couldn't persist.
final class FakeStore: WatcherStore {
    private let saved = Mutex<Data?>(nil)

    func load() async throws -> WatcherState {
        guard let data = saved.withLock({ $0 }) else { return WatcherState() }
        return try JSONDecoder().decode(WatcherState.self, from: data)
    }

    func save(_ updated: WatcherState) async throws {
        let data = try JSONEncoder().encode(updated)
        saved.withLock { $0 = data }
    }
}
