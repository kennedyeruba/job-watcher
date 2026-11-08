import Foundation

/// Jobicy's API, engineering industry, keyed by the job's `id`. Jobicy asks to be read at most
/// once an hour and to be credited with a link to the job's Jobicy `url`. One read gives the
/// newest 100 jobs, about two days' worth.
/// https://jobicy.com/jobs-rss-feed
enum Jobicy {
    static func request() -> HTTPRequest {
        HTTPRequest(url: URL(string: "https://jobicy.com/api/jobs?industry=engineering&count=100")!)
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try JSONDecoder().decode(Response.self, from: body).jobs.compactMap { job in
            guard let url = URL(string: job.url) else { return nil }
            // "USA", "Anywhere", "EMEA,  LATAM,  Canada,  USA".
            let places = commaSeparatedPlaces(job.jobGeo ?? "")
            return Posting(
                sourceID: source.id,
                postingID: job.id.value,
                title: job.jobTitle.decodingHTMLEntities.trimmed,
                company: job.companyName.decodingHTMLEntities.trimmed,
                location: placesSummary(places),
                locations: places,
                isRemote: true,
                url: url
            )
        }
    }

    private struct Response: Decodable {
        let jobs: [Job]
    }

    private struct Job: Decodable {
        let id: FlexibleID
        let url: String
        let jobTitle: String
        let companyName: String
        let jobGeo: String?
    }
}
