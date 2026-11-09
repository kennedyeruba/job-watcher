import Foundation

/// Why a pasted link couldn't be added as a Source.
public enum AddSourceError: Error, Sendable, Equatable {
    /// The link isn't a Greenhouse, Lever or Ashby company board, job or API link, nor a link to
    /// one of the remote-jobs boards.
    case unsupportedLink
    /// An EU-hosted Lever or Greenhouse board, which job-watcher can't read yet.
    case euHosted
    /// That board is already a Source.
    case alreadyAdded(Source)

    public var message: String {
        switch self {
        case .unsupportedLink:
            "Job Watcher can only add Greenhouse, Lever and Ashby company boards. Paste a link to "
                + "one, such as boards.greenhouse.io/company, jobs.lever.co/company or jobs.ashbyhq.com/company."
        case .euHosted:
            "This is an EU-hosted Lever or Greenhouse board, which Job Watcher can't read yet."
        case .alreadyAdded(let source):
            "\(source.name) (\(source.kind.name)) is already a Source."
        }
    }
}

/// Turns a pasted link into a Source kind plus the company's board identifier (spec story 3).
enum SourceLink {
    /// Recognises board pages, job pages and API URLs for Greenhouse, Lever and Ashby, and any
    /// link to one of the remote-jobs boards.
    static func sourceKind(from link: String) -> SourceKind? {
        var text = link.trimmed
        if !text.contains("://") { text = "https://" + text }
        guard let components = URLComponents(string: text),
              let host = components.host?.lowercased()
        else { return nil }
        let path = components.path.split(separator: "/").map(String.init)
        let query = components.queryItems ?? []
        if let board = remoteJobBoard(host: host) { return board }

        switch host {
        // boards.greenhouse.io/{token}[/jobs/{id}], boards.greenhouse.io/embed/job_board?for={token}
        case "boards.greenhouse.io", "job-boards.greenhouse.io":
            if path.first == "embed" {
                return token(query.first { $0.name == "for" }?.value).map { .greenhouse(boardToken: $0) }
            }
            return token(path.first).map { .greenhouse(boardToken: $0) }
        // boards-api.greenhouse.io/v1/boards/{token}/jobs
        case "boards-api.greenhouse.io", "api.greenhouse.io":
            guard path.count >= 3, path[0] == "v1", path[1] == "boards" else { return nil }
            return token(path[2]).map { .greenhouse(boardToken: $0) }
        // jobs.lever.co/{site}[/{posting id}[/apply]]
        case "jobs.lever.co":
            return token(path.first).map { .lever(site: $0) }
        // api.lever.co/v0/postings/{site}
        case "api.lever.co":
            guard path.count >= 3, path[0] == "v0", path[1] == "postings" else { return nil }
            return token(path[2]).map { .lever(site: $0) }
        // jobs.ashbyhq.com/{board}[/{job id}[/application]]
        case "jobs.ashbyhq.com":
            return token(path.first).map { .ashby(boardName: $0) }
        // api.ashbyhq.com/posting-api/job-board/{board}
        case "api.ashbyhq.com":
            guard path.count >= 3, path[0] == "posting-api", path[1] == "job-board" else { return nil }
            return token(path[2]).map { .ashby(boardName: $0) }
        default:
            return nil
        }
    }

    /// The remote-jobs board whose site `host` is on, with or without "www.".
    private static func remoteJobBoard(host: String) -> SourceKind? {
        let site = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return switch site {
        case "weworkremotely.com": .weWorkRemotely
        case "remoteok.com", "remoteok.io": .remoteOK
        case "remotive.com", "remotive.io": .remotive
        case "himalayas.app": .himalayas
        case "jobicy.com": .jobicy
        case "news.ycombinator.com": .hackerNews
        default: nil
        }
    }

    /// Whether the link is on Lever's or Greenhouse's EU hosting, whose APIs live elsewhere.
    static func isEUHosted(_ link: String) -> Bool {
        var text = link.trimmed
        if !text.contains("://") { text = "https://" + text }
        guard let host = URLComponents(string: text)?.host?.lowercased() else { return false }
        return ["jobs.eu.lever.co", "api.eu.lever.co", "job-boards.eu.greenhouse.io",
                "boards.eu.greenhouse.io", "boards-api.eu.greenhouse.io"].contains(host)
    }

    /// A name for a Source added by link: a company board's from its token, so "duck-duck-go"
    /// becomes "Duck Duck Go", and a remote-jobs board's own name.
    static func name(for kind: SourceKind) -> String {
        guard let boardToken = kind.boardToken else { return kind.name }
        return boardToken
            .split { $0 == "-" || $0 == "_" || $0 == "." }
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }

    private static let tokenCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))

    private static func token(_ candidate: String?) -> String? {
        guard let candidate, !candidate.isEmpty,
              candidate.unicodeScalars.allSatisfy(tokenCharacters.contains)
        else { return nil }
        return candidate
    }
}
