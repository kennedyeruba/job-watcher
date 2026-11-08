import Foundation

/// Remote OK's JSON feed with the `dev` tag, keyed by the job's `id`. Its terms require
/// linking each Posting back to Remote OK, which `url` does. Some of its text is UTF-8 misread
/// as Latin-1, which is put right.
/// https://remoteok.com/api
enum RemoteOK {
    static func request() -> HTTPRequest {
        HTTPRequest(url: URL(string: "https://remoteok.com/api?tag=dev")!)
    }

    /// The first entry is the legal notice, which has no job ID and is skipped.
    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try JSONDecoder().decode([Entry].self, from: body).compactMap { entry in
            guard let id = entry.id?.value, let title = entry.position, let link = entry.url,
                  let url = URL(string: link)
            else { return nil }
            let location = (entry.location ?? "").repairingMisreadUTF8.trimmed
            return Posting(
                sourceID: source.id,
                postingID: id,
                title: title.repairingMisreadUTF8.decodingHTMLEntities.trimmed,
                company: (entry.company ?? "").repairingMisreadUTF8.decodingHTMLEntities.trimmed,
                location: location,
                locations: location.isEmpty ? [] : [location],
                isRemote: true,
                url: url
            )
        }
    }

    private struct Entry: Decodable {
        let id: FlexibleID?
        let position: String?
        let company: String?
        let location: String?
        let url: String?
    }
}

/// A job ID that a feed gives as either a string or a number.
struct FlexibleID: Decodable {
    let value: String

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Int64.self) {
            value = String(number)
        } else {
            value = try container.decode(String.self)
        }
    }
}
