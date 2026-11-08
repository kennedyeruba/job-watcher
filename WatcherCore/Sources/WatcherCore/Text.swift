import Foundation

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The text with HTML character references decoded, as in "R&amp;D" → "R&D" and
    /// "&#8217;" → "’". Feeds put them in titles and company names.
    var decodingHTMLEntities: String {
        guard contains("&") else { return self }
        var result = ""
        var rest = self[...]
        while let ampersand = rest.firstIndex(of: "&") {
            result += rest[..<ampersand]
            rest = rest[ampersand...]
            if let semicolon = rest.prefix(12).firstIndex(of: ";"),
               let decoded = Self.decodeEntity(rest[rest.index(after: rest.startIndex)..<semicolon]) {
                result += decoded
                rest = rest[rest.index(after: semicolon)...]
            } else {
                result += "&"
                rest = rest.dropFirst()
            }
        }
        return result + rest
    }

    /// The text with UTF-8 that was misread as Latin-1 put right, as in "Sothebyâ\u{80}\u{99}s" →
    /// "Sotheby’s". Remote OK serves some text that way. Text that isn't wholly Latin-1, or
    /// whose bytes aren't valid UTF-8, such as a genuine "café", is left alone.
    var repairingMisreadUTF8: String {
        let scalars = unicodeScalars
        guard scalars.contains(where: { $0.value >= 0x80 }),
              scalars.allSatisfy({ $0.value <= 0xFF })
        else { return self }
        let bytes = scalars.map { UInt8($0.value) }
        return String(validating: bytes, as: UTF8.self) ?? self
    }

    private static func decodeEntity(_ name: Substring) -> String? {
        if name.hasPrefix("#x") || name.hasPrefix("#X") {
            return UInt32(name.dropFirst(2), radix: 16).flatMap { Unicode.Scalar($0) }.map { String($0) }
        }
        if name.hasPrefix("#") {
            return UInt32(name.dropFirst()).flatMap { Unicode.Scalar($0) }.map { String($0) }
        }
        return namedEntities[String(name)]
    }

    private static let namedEntities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
        "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”",
        "hellip": "…", "bull": "•", "middot": "·", "eacute": "é", "uuml": "ü", "ouml": "ö",
    ]
}

/// Display text for a list of places, short enough for a notification: "Canada, Mexico and
/// United States", or the first few and how many more.
func placesSummary(_ places: [String]) -> String {
    switch places.count {
    case 0: return ""
    case 1: return places[0]
    case 2...3: return places.dropLast().joined(separator: ", ") + " and " + places[places.count - 1]
    default: return places.prefix(3).joined(separator: ", ") + " and \(places.count - 3) more"
    }
}

/// Splits a comma-separated list of places, as Remotive and Jobicy give them.
func commaSeparatedPlaces(_ text: String) -> [String] {
    text.split(separator: ",").map { String($0).trimmed }.filter { !$0.isEmpty }
}
