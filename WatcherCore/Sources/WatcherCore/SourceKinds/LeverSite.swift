import Foundation

/// A Lever company site, read through the public Postings API and keyed by the posting's `id`.
/// https://github.com/lever/postings-api
enum LeverSite {
    static func request(site: String) -> HTTPRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.lever.co"
        components.path = "/v0/postings/\(site)"
        components.queryItems = [URLQueryItem(name: "mode", value: "json")]
        return HTTPRequest(url: components.url!)
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try JSONDecoder().decode([LeverPosting].self, from: body).compactMap { posting in
            guard let url = URL(string: posting.hostedUrl) else { return nil }
            let primary = posting.categories?.location?.trimmed ?? ""
            let all = (posting.categories?.allLocations ?? []).map(\.trimmed).filter { !$0.isEmpty }
            let isRemote: Bool? = switch posting.workplaceType?.lowercased() {
            case "remote": true
            case "on-site", "onsite", "hybrid": false
            default: nil
            }
            let place = all.isEmpty ? primary : all.joined(separator: " / ")
            return Posting(
                sourceID: source.id,
                postingID: posting.id,
                title: posting.text.trimmed,
                company: source.name,
                location: isRemote == true && !place.localizedCaseInsensitiveContains("remote")
                    ? [place, "Remote"].filter { !$0.isEmpty }.joined(separator: " · ")
                    : place,
                locations: all.isEmpty ? [primary].filter { !$0.isEmpty } : all,
                isRemote: isRemote,
                url: url
            )
        }
    }

    private struct LeverPosting: Decodable {
        let id: String
        let text: String
        let hostedUrl: String
        let categories: Categories?
        /// "remote", "hybrid", "on-site" or "unspecified".
        let workplaceType: String?
    }

    private struct Categories: Decodable {
        let location: String?
        let allLocations: [String]?
    }
}
