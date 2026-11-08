import Foundation

/// The owner's single, editable test of whether a Posting's title is a software engineering or
/// developer role. A title passes when any include keyword matches and no exclude keyword does.
/// Keywords match whole words, ignoring case, and a hyphen counts as a word break ("front-end"
/// is "front end").
public struct RoleFilter: Codable, Sendable, Hashable {
    public var include: [String]
    public var exclude: [String]

    public init(include: [String], exclude: [String]) {
        self.include = include
        self.exclude = exclude
    }

    /// Spec stories 31–32.
    public static let `default` = RoleFilter(
        include: [
            "engineer", "developer", "software", "programmer",
            "frontend", "front-end", "backend", "back-end", "full stack", "full-stack",
            "mobile", "iOS", "Android", "web", "DevOps", "SRE", "platform", "infrastructure",
            "data engineer", "ML engineer",
        ],
        exclude: [
            "sales engineer", "solutions engineer", "support engineer",
            "recruiter", "talent", "manager", "director", "VP", "head of",
        ]
    )

    func accepts(title: String) -> Bool {
        let titleWords = Phrases.words(in: title)
        func matches(_ keyword: String) -> Bool { Phrases.contains(Phrases.words(in: keyword), in: titleWords) }
        return include.contains(where: matches) && !exclude.contains(where: matches)
    }

    /// Keywords trimmed, with ones that contain no words and exact repeats (ignoring case)
    /// removed. "full stack" and "full-stack" match the same titles but are both kept, as the
    /// owner wrote them.
    func tidied() -> RoleFilter {
        RoleFilter(include: Self.tidied(include), exclude: Self.tidied(exclude))
    }

    private static func tidied(_ keywords: [String]) -> [String] {
        var seen = Set<String>()
        return keywords
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { keyword in
                !Phrases.words(in: keyword).isEmpty && seen.insert(keyword.lowercased()).inserted
            }
    }
}
