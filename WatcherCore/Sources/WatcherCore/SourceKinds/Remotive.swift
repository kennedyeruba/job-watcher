import Foundation

/// Remotive's API, software-development category, keyed by the job's `id`. Remotive asks for at
/// most about 4 reads a day and shows jobs 24 hours late; its terms require linking back to
/// the job's Remotive `url`. The public API gave only 13 jobs, from several categories, on
/// 2026-11-08, whatever the category asked for; the Role Filter sorts them.
/// https://github.com/remotive-com/remote-jobs-api
enum Remotive {
    static func request() -> HTTPRequest {
        HTTPRequest(url: URL(string: "https://remotive.com/api/remote-jobs?category=software-development")!)
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try JSONDecoder().decode(Response.self, from: body).jobs.compactMap { job in
            guard let url = URL(string: job.url) else { return nil }
            // "Worldwide", "USA", "Europe, USA, Canada": the places a candidate must be in.
            let location = (job.candidateRequiredLocation ?? "").trimmed
            return Posting(
                sourceID: source.id,
                postingID: job.id.value,
                title: job.title.decodingHTMLEntities.trimmed,
                company: job.companyName.decodingHTMLEntities.trimmed,
                location: location,
                locations: commaSeparatedPlaces(location),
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
        let title: String
        let companyName: String
        let candidateRequiredLocation: String?

        enum CodingKeys: String, CodingKey {
            case id, url, title
            case companyName = "company_name"
            case candidateRequiredLocation = "candidate_required_location"
        }
    }
}
