import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// We Work Remotely's programming category RSS feeds, keyed by each item's `guid`, or its `link`
/// when it has none. The same job can appear in more than one feed; it is one Posting. WWR asks
/// for links back to it, which `link` is.
/// https://weworkremotely.com/remote-job-rss-feed
enum WeWorkRemotely {
    static let feeds = [
        "remote-full-stack-programming-jobs", "remote-back-end-programming-jobs",
        "remote-front-end-programming-jobs", "remote-programming-jobs", "remote-devops-sysadmin-jobs",
    ]

    static func requests() -> [HTTPRequest] {
        feeds.map { HTTPRequest(url: URL(string: "https://weworkremotely.com/categories/\($0).rss")!) }
    }

    static func postings(from body: Data, of source: Source) throws -> [Posting] {
        try RSSItems.parse(body).compactMap { item in
            guard let link = item["link"]?.trimmed, let url = URL(string: link),
                  let heading = item["title"]?.decodingHTMLEntities.trimmed, !heading.isEmpty
            else { return nil }
            // "Company: Title"
            let company: String
            let title: String
            if let colon = heading.range(of: ": ") {
                company = String(heading[..<colon.lowerBound]).trimmed
                title = String(heading[colon.upperBound...]).trimmed
            } else {
                company = ""
                title = heading
            }
            // `region` is "Anywhere in the World", "USA Only", "EMEA Only" and the like;
            // `country`, when given, narrows it to a list of countries.
            let countries = countryNames(in: item["country"] ?? "")
            let region = (item["region"] ?? "").trimmed
            let locations = countries.isEmpty ? [region].filter { !$0.isEmpty } : countries
            let guid = item["guid"]?.trimmed ?? ""
            return Posting(
                sourceID: source.id,
                postingID: guid.isEmpty ? link : guid,
                title: title,
                company: company,
                location: placesSummary(locations),
                locations: locations,
                isRemote: true,
                url: url
            )
        }
    }

    /// The countries in WWR's `country` text, where each starts with its flag, as in
    /// "🇨🇦 Canada and 🇺🇸 United States of America". Splitting at flags, not at "and", keeps
    /// "Bosnia and Herzegovina" whole.
    static func countryNames(in text: String) -> [String] {
        var names: [String] = []
        var current = ""
        var scalars = text.unicodeScalars.makeIterator()
        while let scalar = scalars.next() {
            if isRegionalIndicator(scalar) {
                names.append(current)
                current = ""
                _ = scalars.next() // the flag's second letter
            } else {
                current.unicodeScalars.append(scalar)
            }
        }
        names.append(current)
        return names.map(tidyCountry).filter { !$0.isEmpty }
    }

    private static func isRegionalIndicator(_ scalar: Unicode.Scalar) -> Bool {
        (0x1F1E6...0x1F1FF).contains(scalar.value)
    }

    /// Drops the list's separators: "United States of America, " and "Georgia, and ".
    private static func tidyCountry(_ text: String) -> String {
        var name = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",")))
        if name.hasSuffix(" and") || name == "and" {
            name = String(name.dropLast(3))
        }
        return name.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",")))
    }
}

/// The child elements' text of each `<item>` in an RSS feed.
enum RSSItems {
    struct Unreadable: Error {}

    static func parse(_ data: Data) throws -> [[String: String]] {
        let collector = Collector()
        let parser = XMLParser(data: data)
        parser.delegate = collector
        guard parser.parse() else { throw Unreadable() }
        return collector.items
    }

    private final class Collector: NSObject, XMLParserDelegate {
        var items: [[String: String]] = []
        private var item: [String: String]?
        private var element: String?
        private var text = ""

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            if elementName == "item" {
                item = [:]
            } else if item != nil {
                element = elementName
                text = ""
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if element != nil { text += string }
        }

        func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
            if element != nil { text += String(decoding: CDATABlock, as: UTF8.self) }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?) {
            if elementName == "item" {
                if let item { items.append(item) }
                item = nil
            } else if elementName == element {
                item?[elementName] = text
                element = nil
            }
        }
    }
}
