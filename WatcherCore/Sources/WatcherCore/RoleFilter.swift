/// The owner's test of whether a Posting's title is a software engineering or developer role.
/// A title passes when any include term matches and no exclude term does. Terms match whole
/// words, ignoring case, and a hyphen counts as a word break ("front-end" is "front end").
struct RoleFilter: Sendable, Hashable {
    var include: [String]
    var exclude: [String]

    /// Spec stories 31–32.
    static let `default` = RoleFilter(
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
        let titleWords = Self.words(in: title)
        func matches(_ term: String) -> Bool { Self.contains(titleWords, phrase: Self.words(in: term)) }
        return include.contains(where: matches) && !exclude.contains(where: matches)
    }

    private static func words(in text: String) -> [Substring] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }
    }

    /// Whether `phrase` appears as consecutive whole words in `words`.
    private static func contains(_ words: [Substring], phrase: [Substring]) -> Bool {
        guard !phrase.isEmpty, phrase.count <= words.count else { return false }
        return (0...(words.count - phrase.count)).contains { start in
            words[start..<(start + phrase.count)].elementsEqual(phrase)
        }
    }
}
