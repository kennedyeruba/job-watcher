import Foundation
import WatcherCore

/// The real HTTP transport Watcher core reads Sources through.
struct URLSessionTransport: HTTPTransport {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url, timeoutInterval: 30)
        urlRequest.setValue("job-watcher/0.1 (personal job alerts)", forHTTPHeaderField: "User-Agent")
        let (body, response) = try await URLSession.shared.data(for: urlRequest)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        AppLog.info("GET \(request.url.absoluteString) → \(status), \(body.count) bytes")
        return HTTPResponse(status: status, body: body)
    }
}
