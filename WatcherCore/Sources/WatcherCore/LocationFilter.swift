/// The owner's own country, city and the wider regions containing them.
public struct HomeRegion: Codable, Sendable, Hashable {
    public var country: String
    public var city: String
    /// Regions that contain the country, such as "Africa" or "EMEA".
    public var regions: [String]

    public init(country: String, city: String, regions: [String]) {
        self.country = country
        self.city = city
        self.regions = regions
    }

    public static let `default` = HomeRegion(country: "Ghana", city: "Accra", regions: ["Africa", "EMEA"])
}

/// The owner's chosen rule for which work locations count (spec stories 34–40).
public struct LocationFilter: Codable, Sendable, Hashable {
    public enum Option: String, Codable, Sendable, CaseIterable {
        /// Worldwide roles, roles open to a region containing the Home Region, or roles in the
        /// Home Region's country or city.
        case openToMyRegion
        /// Any role marked remote, wherever it is restricted to.
        case anyRemote
        /// No location filtering.
        case anywhere
    }

    public var option: Option
    public var homeRegion: HomeRegion
    /// Whether a Posting with No Stated Location counts.
    public var countsNoStatedLocation: Bool

    public init(option: Option, homeRegion: HomeRegion, countsNoStatedLocation: Bool) {
        self.option = option
        self.homeRegion = homeRegion
        self.countsNoStatedLocation = countsNoStatedLocation
    }

    public static let `default` = LocationFilter(option: .openToMyRegion, homeRegion: .default, countsNoStatedLocation: true)

    /// A Posting passes when any one of its locations qualifies. A Posting whose locations
    /// state nothing (none, or only words like "Remote") has No Stated Location and passes
    /// when `countsNoStatedLocation` is on.
    func accepts(_ posting: Posting) -> Bool {
        if option == .anywhere { return true }
        let locations = Self.locationTexts(of: posting).map { JudgedLocation($0, homeRegion: homeRegion) }
        // A remote flag on its own states no place, so it doesn't make a location stated.
        guard locations.contains(where: { $0.isStated }) else { return countsNoStatedLocation }
        switch option {
        case .anywhere:
            return true
        case .anyRemote:
            return posting.isRemote == true || locations.contains { $0.saysRemote || $0.isWorldwide }
        case .openToMyRegion:
            return locations.contains { $0.isStated && $0.isOpenToHomeRegion }
        }
    }

    /// The location texts to judge. Postings saved before ticket 03 have no `locations` until
    /// their Source lists them again (Closed Postings never are), so their display text stands
    /// in for them.
    private static func locationTexts(of posting: Posting) -> [String] {
        if !posting.locations.isEmpty { return posting.locations }
        return posting.location.isEmpty ? [] : [posting.location]
    }
}

/// What one location text says, judged against the Home Region.
private struct JudgedLocation {
    /// Says something beyond "Remote", "Home based" and the like.
    let isStated: Bool
    let saysRemote: Bool
    let isWorldwide: Bool
    /// Qualifies under Open to my region: it doesn't exclude the Home Region, and it either
    /// names the Home Region's country or city, or names no other country and is worldwide or
    /// names a region containing the Home Region. Places after "except", "excluding" and the
    /// like are exclusions, not restrictions.
    let isOpenToHomeRegion: Bool

    init(_ text: String, homeRegion: HomeRegion) {
        let words = Phrases.words(in: text)
        let exclusionStart = words.firstIndex { PlaceNames.exclusionWords.contains($0) } ?? words.count
        let included = Array(words[..<exclusionStart])
        let excluded = Array(words[exclusionStart...])

        let homeCountry = Phrases.words(in: homeRegion.country)
        let homeCity = Phrases.words(in: homeRegion.city)
        let homeRegions = homeRegion.regions.map(Phrases.words(in:))
        func namesHome(_ words: [String]) -> Bool {
            Phrases.contains(homeCountry, in: words) || Phrases.contains(homeCity, in: words)
        }
        func namesHomeRegion(_ words: [String]) -> Bool {
            homeRegions.contains { Phrases.contains($0, in: words) }
        }

        var otherCountries = PlaceNames.countries(in: included)
        otherCountries.remove(PlaceNames.country(named: homeCountry))
        let excludesHome = namesHome(excluded) || namesHomeRegion(excluded)

        isWorldwide = PlaceNames.worldwideTerms.contains { Phrases.contains($0, in: included) }
        saysRemote = PlaceNames.remoteTerms.contains { Phrases.contains($0, in: words) }
        isStated = isWorldwide || namesHome(words) || namesHomeRegion(words) || !otherCountries.isEmpty
            || words.contains { !PlaceNames.fillerWords.contains($0) }
        isOpenToHomeRegion = !excludesHome
            && (namesHome(included) || (otherCountries.isEmpty && (isWorldwide || namesHomeRegion(included))))
    }
}
