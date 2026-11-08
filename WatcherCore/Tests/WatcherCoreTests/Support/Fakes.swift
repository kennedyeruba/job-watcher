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

/// Answers each request from a fixed table and records what was sent. Unknown URLs get a 404.
final class FakeTransport: HTTPTransport {
    private let replies: [URL: Reply]
    private let sentRequests = Mutex<[HTTPRequest]>([])

    init(_ replies: [URL: Reply]) {
        self.replies = replies
    }

    var sent: [HTTPRequest] { sentRequests.withLock { $0 } }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        sentRequests.withLock { $0.append(request) }
        switch replies[request.url] {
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
}

final class FakeStore: WatcherStore {
    private let state = Mutex(WatcherState())

    func load() async throws -> WatcherState { state.withLock { $0 } }

    func save(_ updated: WatcherState) async throws {
        state.withLock { $0 = updated }
    }
}
