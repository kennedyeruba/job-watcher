/// Whole-word, case-insensitive phrase matching shared by the Role Filter and the Location
/// Filter. Anything that isn't a letter or digit separates words, so "front-end" is "front end"
/// and "U.S." is "u s".
enum Phrases {
    static func words(in text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// Where `phrase` starts as consecutive whole words in `words`.
    static func starts(of phrase: [String], in words: [String]) -> [Int] {
        guard !phrase.isEmpty, phrase.count <= words.count else { return [] }
        return (0...(words.count - phrase.count)).filter { start in
            words[start..<(start + phrase.count)].elementsEqual(phrase)
        }
    }

    static func contains(_ phrase: [String], in words: [String]) -> Bool {
        !starts(of: phrase, in: words).isEmpty
    }
}
