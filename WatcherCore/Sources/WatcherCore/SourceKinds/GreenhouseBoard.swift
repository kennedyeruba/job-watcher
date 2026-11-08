import Foundation

/// A Greenhouse company board, read through the public Job Board API and keyed by the job's `id`.
/// https://developers.greenhouse.io/job-board.html
enum GreenhouseBoard {
    private static let boardsURL = URL(string: "https://boards-api.greenhouse.io/v1/boards/")!

    static func request(boardToken: String) -> HTTPRequest {
        HTTPRequest(url: boardsURL.appending(path: boardToken).appending(path: "jobs"))
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        let board = try JSONDecoder().decode(Board.self, from: body)
        return board.jobs.compactMap { job in
            guard let url = URL(string: job.absoluteURL) else { return nil }
            return Posting(
                sourceID: source.id,
                postingID: String(job.id),
                title: job.title.trimmingCharacters(in: .whitespacesAndNewlines),
                company: source.name,
                location: job.location?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                url: url
            )
        }
    }

    private struct Board: Decodable {
        let jobs: [Job]
    }

    private struct Job: Decodable {
        let id: Int64
        let title: String
        let absoluteURL: String
        let location: Location?

        enum CodingKeys: String, CodingKey {
            case id, title, location
            case absoluteURL = "absolute_url"
        }
    }

    private struct Location: Decodable {
        let name: String?
    }
}
