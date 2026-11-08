import Foundation

/// Himalayas' search API for "engineer", keyed by the job's `guid`. Himalayas lists far more
/// engineering roles a day than a few pages hold, so the search asks only for roles open to the
/// Home Region's country, which Himalayas counts as including worldwide ones; the Location
/// Filter still judges each one. That is about 20 roles a day (checked 2026-11-08), so 5 pages
/// cover several days. Its terms require opening `applicationLink` unchanged.
/// https://himalayas.app/api
enum Himalayas {
    /// Pages of 20 read on each Check.
    static let pageCount = 5

    static func requests(homeRegion: HomeRegion) -> [HTTPRequest] {
        (1...pageCount).map { page in
            var components = URLComponents(string: "https://himalayas.app/jobs/api/search")!
            components.queryItems = [
                URLQueryItem(name: "q", value: "engineer"),
                URLQueryItem(name: "country", value: homeRegion.country),
                URLQueryItem(name: "sort", value: "recent"),
                URLQueryItem(name: "page", value: String(page)),
            ]
            return HTTPRequest(url: components.url!)
        }
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try JSONDecoder().decode(Response.self, from: body).jobs.compactMap { job in
            guard let url = URL(string: job.applicationLink ?? job.guid) else { return nil }
            // The countries a candidate must be in; none means worldwide.
            let countries = (job.locationRestrictions ?? []).map(\.trimmed).filter { !$0.isEmpty }
            let locations = countries.isEmpty ? ["Worldwide"] : countries
            return Posting(
                sourceID: source.id,
                postingID: job.guid,
                title: job.title.decodingHTMLEntities.trimmed,
                company: job.companyName.decodingHTMLEntities.trimmed,
                location: placesSummary(locations),
                locations: locations,
                isRemote: true,
                url: url
            )
        }
    }

    private struct Response: Decodable {
        let jobs: [Job]
    }

    private struct Job: Decodable {
        let guid: String
        let title: String
        let companyName: String
        let locationRestrictions: [String]?
        let applicationLink: String?
    }
}
