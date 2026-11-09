import Foundation

/// Hacker News "Who is hiring", read through the official Firebase API: the newest "Ask HN: Who
/// is hiring?" story from the `whoishiring` account, whose top-level comments are the Postings,
/// keyed by comment ID. A new month's story replaces the old one by itself, so the old thread's
/// Postings close and the new one's are New Postings.
/// https://github.com/HackerNews/API
enum HackerNews {
    static let userURL = URL(string: "https://hacker-news.firebaseio.com/v0/user/whoishiring.json")!

    static func itemURL(_ id: Int) -> URL {
        URL(string: "https://hacker-news.firebaseio.com/v0/item/\(id).json")!
    }

    /// How many of the account's newest submissions are searched for the story; it posts three
    /// stories a month.
    static let storiesSearched = 10

    /// Comments read at once, to keep a new thread's first read (hundreds of comments) short.
    static let concurrentReads = 8

    static func read(for source: Source, known: [String: Posting], using fetch: @escaping SourceFetch) async throws -> [Posting] {
        let decoder = JSONDecoder()
        let user = try decoder.decode(User.self, from: try await fetch(HTTPRequest(url: userURL)))
        var story: Item?
        for id in (user.submitted ?? []).prefix(storiesSearched) {
            let item = try decoder.decode(Item?.self, from: try await fetch(HTTPRequest(url: itemURL(id))))
            if let item, item.type == "story", item.title?.hasPrefix("Ask HN: Who is hiring?") == true {
                story = item
                break
            }
        }
        guard let story else { throw NoStory() }

        // Comments already remembered aren't read again.
        let comments = story.kids ?? []
        var read: [Int: Item?] = [:]
        let unread = comments.filter { known[String($0)] == nil }
        for start in stride(from: 0, to: unread.count, by: concurrentReads) {
            let batch = unread[start..<min(start + concurrentReads, unread.count)]
            try await withThrowingTaskGroup(of: (Int, Item?).self) { group in
                for id in batch {
                    group.addTask {
                        (id, try JSONDecoder().decode(Item?.self, from: try await fetch(HTTPRequest(url: itemURL(id)))))
                    }
                }
                for try await (id, item) in group {
                    read[id] = item
                }
            }
        }

        return comments.compactMap { id in
            if let posting = known[String(id)] {
                // Remembered before job seekers were left out.
                return isJobSeeker(HackerNewsText.firstLine(of: posting.fullText ?? "")) ? nil : posting
            }
            guard let item = read[id] ?? nil, item.deleted != true, item.dead != true,
                  let text = item.text, !text.isEmpty, !isJobSeeker(HackerNewsText.firstLine(of: text))
            else { return nil }
            return posting(commentID: id, html: text, of: source)
        }
    }

    /// One top-level comment as a Posting: its title, company and locations from its first line.
    static func posting(commentID: Int, html: String, of source: Source) -> Posting {
        let line = FirstLine(HackerNewsText.firstLine(of: html))
        return Posting(
            sourceID: source.id,
            postingID: String(commentID),
            title: line.title,
            company: line.company,
            location: line.locations.joined(separator: " | "),
            locations: line.locations,
            isRemote: line.isRemote,
            url: URL(string: "https://news.ycombinator.com/item?id=\(commentID)")!,
            fullText: HackerNewsText.plainText(of: html)
        )
    }

    /// A comment by someone looking for work rather than hiring, which breaks the thread's rules:
    /// its first line opens "I'm" or "I am" and doesn't mention hiring ("I'm hiring a …" is kept).
    static func isJobSeeker(_ firstLine: String) -> Bool {
        firstLine.firstMatch(of: /(?i)^(i'm|i’m|i am)\b/) != nil && firstLine.firstMatch(of: /(?i)\bhiring\b/) == nil
    }

    struct NoStory: Error {}

    private struct User: Decodable {
        let submitted: [Int]?
    }

    private struct Item: Decodable {
        let type: String?
        let title: String?
        let text: String?
        let kids: [Int]?
        let deleted: Bool?
        let dead: Bool?
    }
}

/// Turns a comment's HTML into plain text.
enum HackerNewsText {
    /// Everything before the first paragraph break, as plain text.
    static func firstLine(of html: String) -> String {
        let end = [html.range(of: "<p>"), html.range(of: "\n")].compactMap { $0?.lowerBound }.min() ?? html.endIndex
        return plainText(of: String(html[..<end]))
    }

    /// The comment with paragraphs as blank lines, tags removed and HTML decoded.
    static func plainText(of html: String) -> String {
        html.replacingOccurrences(of: "<p>", with: "\n\n")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .decodingHTMLEntities
            .trimmed
    }
}

/// What a "Who is hiring" comment's first line says, by convention
/// `Company | Role | Location | REMOTE | …`. The parts after the company are sorted into roles,
/// places, and details such as pay and contract type; a part over 100 characters is prose and
/// is left out. A line without "|" is all title, with its places read from the pieces between
/// dashes, as in "Software Engineer — Remote — US Only"; when it says "Acme is hiring …", Acme
/// is the company and the rest is the title.
struct FirstLine {
    let company: String
    let title: String
    let locations: [String]
    /// True when a place says remote, false when it says only onsite or hybrid, nil otherwise.
    let isRemote: Bool?

    init(_ line: String) {
        let parts = line.split(separator: "|").map { String($0).trimmed }.filter { !$0.isEmpty }
        var roles: [String] = []
        var places: [String] = []
        var hiringTitle: String?
        if parts.count >= 2 {
            company = Self.withoutLinks(parts[0])
        } else {
            let hiring = Self.hiring(in: line.trimmed)
            company = hiring?.company ?? ""
            hiringTitle = hiring?.title
            let pieces = line.replacingOccurrences(of: #"\s+-\s+|[—–]"#, with: "\u{1}", options: .regularExpression)
                .split(separator: "\u{1}").map { String($0).trimmed }.filter { !$0.isEmpty }
            places = pieces.count >= 2 ? pieces.filter { !Self.isRole($0) && Self.isPlace($0) } : []
        }
        for part in parts.count >= 2 ? Array(parts.dropFirst()) : [] {
            let text = Self.withoutLinks(part)
            if text.isEmpty { continue }
            if text.count > 100 || Self.isRole(text) {
                if text.count <= 100 { roles.append(text) }
                // "Senior Engineer (Remote, US only)": the brackets say where.
                places += Self.bracketed(in: text).filter(Self.isPlace)
            } else if Self.isPlace(text) {
                places.append(text)
            } else if !Self.isDetail(part) {
                roles.append(text)
            }
        }
        let rest = parts.count >= 2 ? parts.dropFirst().joined(separator: " | ") : line.trimmed
        title = roles.isEmpty ? hiringTitle ?? rest : roles.joined(separator: " | ")
        locations = places
        let words = places.map(Phrases.words(in:))
        if words.contains(where: { w in PlaceNames.remoteTerms.contains { Phrases.contains($0, in: w) } }) {
            isRemote = true
        } else if words.contains(where: { w in Self.onsiteTerms.contains { Phrases.contains($0, in: w) } }) {
            isRemote = false
        } else {
            isRemote = nil
        }
    }

    /// Names a job: words that only roles use.
    private static func isRole(_ part: String) -> Bool {
        let words = Phrases.words(in: part)
        return roleTerms.contains { Phrases.contains($0, in: words) }
    }

    /// Says where: a country, region, city, remote or onsite, or a US state or Canadian
    /// province code after a comma, as in "Jersey City, NJ".
    static func isPlace(_ part: String) -> Bool {
        let words = Phrases.words(in: part)
        if !PlaceNames.countries(in: words).isEmpty { return true }
        let terms = PlaceNames.worldwideTerms + PlaceNames.remoteTerms + onsiteTerms + regionTerms + cityTerms
        if terms.contains(where: { Phrases.contains($0, in: words) }) { return true }
        return part.matches(of: /,\s*([A-Z]{2})\b/).contains { stateCodes.contains(String($0.output.1)) }
    }

    private static let stateCodes: Set<String> = [
        "AL", "AK", "AZ", "AR", "CA", "CO", "CT", "DE", "FL", "GA", "HI", "ID", "IL", "IN", "IA", "KS",
        "KY", "LA", "ME", "MD", "MA", "MI", "MN", "MS", "MO", "MT", "NE", "NV", "NH", "NJ", "NM", "NY",
        "NC", "ND", "OH", "OK", "OR", "PA", "RI", "SC", "SD", "TN", "TX", "UT", "VT", "VA", "WA", "WV",
        "WI", "WY", "DC", "ON", "QC", "BC", "AB", "MB", "NS",
    ]

    /// Pay, contract type, visas and links.
    private static func isDetail(_ part: String) -> Bool {
        if part.contains("$") || part.contains("€") || part.contains("£") || part.contains("http") || part.contains("www.") {
            return true
        }
        let words = Phrases.words(in: part)
        return detailTerms.contains { Phrases.contains($0, in: words) }
    }

    /// "Duranta is hiring a computer vision engineer, …" → ("Duranta", "Computer vision
    /// engineer, …"). Lines in the first person ("We are hiring …") aren't split.
    private static func hiring(in line: String) -> (company: String, title: String)? {
        guard let match = line.firstMatch(of: /(?i)^(.{1,80}?)\s+(?:is|are)\s+hiring\s+(?:for\s+)?(.+)$/) else { return nil }
        let company = withoutLinks(String(match.1)).trimmingCharacters(in: CharacterSet(charactersIn: " -–—,:"))
        guard !company.isEmpty, company.firstMatch(of: /(?i)^(we|i|i'm|i am|our)\b/) == nil else { return nil }
        let role = String(match.2).trimmed.replacing(/(?i)^(a|an)\s+/, with: "")
        guard let first = role.first else { return nil }
        return (company, first.uppercased() + role.dropFirst())
    }

    private static func bracketed(in part: String) -> [String] {
        var found: [String] = []
        var rest = part[...]
        while let open = rest.firstIndex(of: "("), let close = rest[open...].firstIndex(of: ")") {
            found.append(String(rest[rest.index(after: open)..<close]).trimmed)
            rest = rest[rest.index(after: close)...]
        }
        return found
    }

    private static func withoutLinks(_ text: String) -> String {
        text.replacingOccurrences(of: #"\(?\s*(https?://|www\.)[^\s)]*\s*\)?"#, with: "", options: .regularExpression)
            .trimmed
    }

    private static let roleTerms: [[String]] = [
        "engineer", "engineers", "engineering", "developer", "developers", "programmer", "designer",
        "manager", "scientist", "architect", "analyst", "lead", "sre", "devops", "dev", "devs",
        "backend", "back end", "frontend", "front end", "fullstack", "full stack",
        "researcher", "director", "head of", "vp", "cto", "founding", "swe", "staff", "principal",
        "recruiter", "consultant", "specialist", "administrator", "technician", "writer", "marketer",
    ].map(Phrases.words(in:))

    static let onsiteTerms: [[String]] = ["onsite", "on site", "in office", "in person", "hybrid"].map(Phrases.words(in:))

    private static let regionTerms: [[String]] = [
        "emea", "europe", "eu", "americas", "north america", "latin america", "latam", "south america",
        "apac", "asia", "africa", "middle east", "oceania", "nordics", "worldwide",
    ].map(Phrases.words(in:))

    /// Common tech hubs, so a line naming only a city has a stated location.
    private static let cityTerms: [[String]] = [
        "san francisco", "sf", "bay area", "sf bay area", "new york", "nyc", "boston", "seattle",
        "austin", "los angeles", "la", "chicago", "denver", "washington dc", "dc", "atlanta",
        "toronto", "vancouver", "montreal", "london", "berlin", "munich", "paris", "amsterdam",
        "dublin", "stockholm", "zurich", "barcelona", "madrid", "lisbon", "tel aviv", "bangalore",
        "bengaluru", "singapore", "sydney", "melbourne", "tokyo", "palo alto", "mountain view",
        "menlo park", "san jose", "san diego", "oakland", "brooklyn", "cambridge", "pittsburgh",
        "miami", "portland", "philadelphia", "copenhagen", "oslo", "helsinki", "warsaw", "prague",
        "vienna", "lagos", "nairobi", "accra", "cape town",
    ].map(Phrases.words(in:))

    private static let detailTerms: [[String]] = [
        "full time", "fulltime", "part time", "contract", "contractor", "freelance", "permanent",
        "visa", "visas", "equity", "salary", "internship", "internships",
    ].map(Phrases.words(in:))
}
