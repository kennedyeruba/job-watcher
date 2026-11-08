import Foundation

/// An Ashby job board, read through the public Job Posting API, keyed by the job's `id`. The
/// API documents no ID, but returns a stable one (checked 2026-11-08); a job without it is
/// keyed by its `jobUrl`, which would change if the company renamed its board.
/// https://developers.ashbyhq.com/docs/public-job-posting-api
enum AshbyBoard {
    static func request(boardName: String) -> HTTPRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.ashbyhq.com"
        components.path = "/posting-api/job-board/\(boardName)"
        return HTTPRequest(url: components.url!)
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try JSONDecoder().decode(Board.self, from: body).jobs.compactMap { job in
            guard job.isListed ?? true, let url = URL(string: job.jobUrl) else { return nil }
            let locations = ([job.location] + (job.secondaryLocations ?? []).map(\.location))
                .compactMap { $0?.trimmed }
                .filter { !$0.isEmpty }
            return Posting(
                sourceID: source.id,
                postingID: job.id ?? job.jobUrl,
                title: job.title.trimmed,
                company: source.name,
                location: locations.joined(separator: " / "),
                locations: locations,
                isRemote: job.isRemote,
                url: url
            )
        }
    }

    private struct Board: Decodable {
        let jobs: [Job]
    }

    private struct Job: Decodable {
        let id: String?
        let title: String
        let jobUrl: String
        let location: String?
        let secondaryLocations: [SecondaryLocation]?
        let isRemote: Bool?
        let isListed: Bool?
    }

    private struct SecondaryLocation: Decodable {
        let location: String?
    }
}
