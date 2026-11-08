/// The words the Location Filter recognises in location text.
enum PlaceNames {
    static let worldwideTerms: [[String]] = [
        "worldwide", "world wide", "anywhere", "global", "globally", "everywhere",
        "any location", "international",
    ].map(Phrases.words(in:))

    static let remoteTerms: [[String]] = [
        "remote", "remotely", "home based", "work from home", "wfh", "distributed", "telecommute",
    ].map(Phrases.words(in:))

    /// Words that say nothing about where: a location made only of these is No Stated Location.
    static let fillerWords: Set<String> = [
        "remote", "remotely", "home", "based", "office", "hybrid", "onsite", "on", "site",
        "fully", "full", "time", "only", "work", "working", "from", "in", "or", "and", "the", "a",
        "of", "position", "flexible", "wfh", "distributed", "friendly", "first", "telecommute",
        "any", "location", "locations", "team",
    ]

    /// Words that start a list of places a role is *not* open to, as in "Worldwide except US"
    /// or "EMEA (excluding Russia)".
    static let exclusionWords: Set<String> = ["except", "excluding", "excl", "exclude", "excludes", "not", "outside"]

    /// The canonical names of the countries named in `words`, longest names first, so
    /// "South Africa" is the country and not the region "Africa".
    static func countries(in words: [String]) -> Set<String> {
        var found = Set<String>()
        var index = 0
        while index < words.count {
            var consumed = 1
            for length in stride(from: min(longestCountryName, words.count - index), through: 1, by: -1) {
                let phrase = words[index..<(index + length)].joined(separator: " ")
                if let country = countryByName[phrase] {
                    found.insert(country)
                    consumed = length
                    break
                }
            }
            index += consumed
        }
        return found
    }

    /// The canonical name for a country given in words, or the words themselves when unknown.
    static func country(named words: [String]) -> String {
        let phrase = words.joined(separator: " ")
        return countryByName[phrase] ?? phrase
    }

    private static let countryByName: [String: String] = {
        var byName: [String: String] = [:]
        for entry in countryList {
            let names = entry.split(separator: "|").map { Phrases.words(in: String($0)).joined(separator: " ") }
            for name in names where !name.isEmpty {
                byName[name] = names[0]
            }
        }
        return byName
    }()

    private static let longestCountryName = countryByName.keys.map { $0.split(separator: " ").count }.max() ?? 1

    /// "Canonical name|alias|alias…"
    private static let countryList = [
        "Afghanistan", "Albania", "Algeria", "Andorra", "Angola", "Antigua and Barbuda", "Argentina",
        "Armenia", "Australia", "Austria", "Azerbaijan", "Bahamas", "Bahrain", "Bangladesh",
        "Barbados", "Belarus", "Belgium", "Belize", "Benin", "Bhutan", "Bolivia",
        "Bosnia and Herzegovina|Bosnia", "Botswana", "Brazil|Brasil", "Brunei", "Bulgaria",
        "Burkina Faso", "Burundi", "Cabo Verde|Cape Verde", "Cambodia", "Cameroon", "Canada",
        "Central African Republic", "Chad", "Chile", "China|PRC|Mainland China", "Colombia",
        "Comoros", "Republic of the Congo|Congo|Congo Brazzaville",
        "Democratic Republic of the Congo|DRC|DR Congo|Congo Kinshasa", "Costa Rica",
        "Côte d'Ivoire|Cote d'Ivoire|Ivory Coast", "Croatia", "Cuba", "Cyprus",
        "Czechia|Czech Republic", "Denmark", "Djibouti", "Dominica", "Dominican Republic",
        "Ecuador", "Egypt", "El Salvador", "Equatorial Guinea", "Eritrea", "Estonia",
        "Eswatini|Swaziland", "Ethiopia", "Fiji", "Finland", "France", "Gabon", "Gambia|The Gambia",
        "Georgia", "Germany|Deutschland", "Ghana", "Greece", "Grenada", "Guatemala", "Guinea",
        "Guinea-Bissau", "Guyana", "Haiti", "Honduras", "Hong Kong", "Hungary", "Iceland", "India",
        "Indonesia", "Iran", "Iraq", "Ireland", "Israel", "Italy", "Jamaica", "Japan", "Jordan",
        "Kazakhstan", "Kenya", "Kiribati", "Kosovo", "Kuwait", "Kyrgyzstan", "Laos", "Latvia",
        "Lebanon", "Lesotho", "Liberia", "Libya", "Liechtenstein", "Lithuania", "Luxembourg",
        "Macau|Macao", "Madagascar", "Malawi", "Malaysia", "Maldives", "Mali", "Malta",
        "Marshall Islands", "Mauritania", "Mauritius", "Mexico", "Micronesia", "Moldova", "Monaco",
        "Mongolia", "Montenegro", "Morocco", "Mozambique", "Myanmar|Burma", "Namibia", "Nauru",
        "Nepal", "Netherlands|The Netherlands|Holland", "New Zealand", "Nicaragua", "Niger",
        "Nigeria", "North Korea", "North Macedonia|Macedonia", "Norway", "Oman", "Pakistan", "Palau",
        "Palestine", "Panama", "Papua New Guinea", "Paraguay", "Peru", "Philippines", "Poland",
        "Portugal", "Puerto Rico", "Qatar", "Romania", "Russia|Russian Federation", "Rwanda",
        "Saint Kitts and Nevis", "Saint Lucia", "Saint Vincent and the Grenadines", "Samoa",
        "San Marino", "São Tomé and Príncipe|Sao Tome and Principe", "Saudi Arabia|KSA", "Senegal",
        "Serbia", "Seychelles", "Sierra Leone", "Singapore", "Slovakia", "Slovenia",
        "Solomon Islands", "Somalia", "South Africa|RSA", "South Korea|Korea|Republic of Korea",
        "South Sudan", "Spain|España", "Sri Lanka", "Sudan", "Suriname", "Sweden",
        "Switzerland", "Syria", "Taiwan", "Tajikistan", "Tanzania", "Thailand",
        "Timor-Leste|East Timor", "Togo", "Tonga", "Trinidad and Tobago", "Tunisia",
        "Türkiye|Turkey|Turkiye", "Turkmenistan", "Tuvalu", "Uganda", "Ukraine",
        "United Arab Emirates|UAE|U.A.E.",
        "United Kingdom|UK|U.K.|Great Britain|Britain|England|Scotland|Wales|Northern Ireland",
        "United States|USA|US|U.S.|U.S.A.|United States of America", "Uruguay", "Uzbekistan",
        "Vanuatu", "Vatican City|Holy See", "Venezuela", "Vietnam|Viet Nam", "Yemen", "Zambia",
        "Zimbabwe",
    ]
}
