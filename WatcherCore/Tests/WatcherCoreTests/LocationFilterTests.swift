import Foundation
import Testing
import WatcherCore

/// Whether a software engineering role listed at `location` is a Match under `filter`.
private func matches(location: String?, under filter: LocationFilter = .default) async throws -> Bool {
    let harness = Harness(canonicalLists: [.init(id: 1, title: "Software Engineer", location: location)])
    try await harness.watcher.setLocationFilter(filter)
    _ = try await harness.watcher.checkNow()
    return try await !harness.watcher.matches().isEmpty
}

private func filter(
    _ option: LocationFilter.Option = .openToMyRegion,
    home: HomeRegion = .default,
    countsNoStatedLocation: Bool = true
) -> LocationFilter {
    LocationFilter(option: option, homeRegion: home, countsNoStatedLocation: countsNoStatedLocation)
}

/// Spec stories 34–40 and ticket 03's tests.
@Suite("Location Filter")
struct LocationFilterTests {
    // MARK: Open to my region (the default)

    @Test("Open to my region rejects locations naming another country", arguments: [
        "South Africa (Remote)", "Remote, Germany", "USA (Remote)", "Remote - US only",
        "Office Based - London, UK", "Office Based - Taipei, Taiwan", "Lagos, Nigeria",
        "Remote (Kenya)",
    ])
    func rejectsAnotherCountry(location: String) async throws {
        #expect(try await matches(location: location) == false)
    }

    @Test("Open to my region rejects regions that don't contain the Home Region", arguments: [
        "Home Based - Americas", "Home Based - APAC", "Europe", "Remote - LATAM",
        "Worldwide except Ghana", "EMEA (excluding Africa)",
    ])
    func rejectsOtherRegions(location: String) async throws {
        #expect(try await matches(location: location) == false)
    }

    @Test("Open to my region accepts worldwide, containing regions and the home country or city", arguments: [
        "EMEA", "Remote - Africa", "Home based - Worldwide", "Remote, Global", "Accra, Ghana",
        "Anywhere", "Home based - EMEA", "Remote (Ghana, Nigeria or Kenya)", "Accra",
        "Remote — Africa / EMEA", "Remote - West Africa", "Sub-Saharan Africa",
        "Europe, Middle East & Africa", "Worldwide except US", "EMEA (excluding Russia)",
    ])
    func acceptsOpenToMyRegion(location: String) async throws {
        #expect(try await matches(location: location))
    }

    @Test("A multi-location Posting matches if any one location qualifies")
    func anyLocationQualifies() async throws {
        #expect(try await matches(location: "Home Based - Americas; Home based - EMEA"))
        #expect(try await matches(location: "Office Based - Beijing, China; Home based - Worldwide"))
        #expect(try await matches(location: "Home Based - Americas; Home Based - APAC") == false)
        #expect(try await matches(location: "USA (Remote); Office Based - London, UK") == false)
    }

    // MARK: No Stated Location

    @Test("No Stated Location follows the toggle", arguments: [
        Optional("Remote"), Optional("Home based"), Optional("Fully remote"), Optional(""), nil,
    ])
    func noStatedLocationFollowsToggle(location: String?) async throws {
        #expect(try await matches(location: location, under: filter(countsNoStatedLocation: true)))
        #expect(try await matches(location: location, under: filter(countsNoStatedLocation: false)) == false)
    }

    @Test("Plain Remote alongside a stated location is judged by the stated one")
    func plainRemoteBesideAStatedLocation() async throws {
        #expect(try await matches(location: "Remote; USA", under: filter(countsNoStatedLocation: true)) == false)
        #expect(try await matches(location: "Remote; EMEA", under: filter(countsNoStatedLocation: false)))
    }

    // MARK: Any remote and Anywhere

    @Test("Any remote accepts any role marked remote, wherever it is restricted to", arguments: [
        "USA (Remote)", "Home Based - APAC", "Remote, Germany", "Home based - Worldwide", "Remote; USA",
    ])
    func anyRemoteAcceptsRemote(location: String) async throws {
        #expect(try await matches(location: location, under: filter(.anyRemote)))
    }

    @Test("Any remote rejects office roles", arguments: ["Office Based - London, UK", "Accra, Ghana"])
    func anyRemoteRejectsOffices(location: String) async throws {
        #expect(try await matches(location: location, under: filter(.anyRemote)) == false)
    }

    @Test("Under Any remote, No Stated Location follows the toggle too", arguments: [Optional("Remote"), nil])
    func anyRemoteNoStatedLocation(location: String?) async throws {
        #expect(try await matches(location: location, under: filter(.anyRemote, countsNoStatedLocation: true)))
        #expect(try await matches(location: location, under: filter(.anyRemote, countsNoStatedLocation: false)) == false)
    }

    @Test("Anywhere accepts everything", arguments: [
        Optional("Office Based - London, UK"), Optional("USA (Remote)"), Optional("Remote"), nil,
    ])
    func anywhereAcceptsEverything(location: String?) async throws {
        #expect(try await matches(location: location, under: filter(.anywhere, countsNoStatedLocation: false)))
    }

    // MARK: Home Region

    @Test func changingTheHomeRegionChangesTheOutcome() async throws {
        let berlin = filter(home: HomeRegion(country: "Germany", city: "Berlin", regions: ["Europe", "EMEA"]))

        #expect(try await matches(location: "Remote, Germany", under: berlin))
        #expect(try await matches(location: "Europe", under: berlin))
        #expect(try await matches(location: "Accra, Ghana", under: berlin) == false)
        #expect(try await matches(location: "Remote - Africa", under: berlin) == false)
    }

    @Test func onlyTheListedRegionsCount() async throws {
        let westAfrica = filter(home: HomeRegion(country: "Ghana", city: "Accra", regions: ["West Africa"]))

        #expect(try await matches(location: "Remote - West Africa", under: westAfrica))
        #expect(try await matches(location: "EMEA", under: westAfrica) == false)
    }

    // MARK: Through Checks and restarts

    @Test func changingTheFilterChangesTheMatchesStraightAway() async throws {
        let harness = Harness(canonicalLists: [
            .init(id: 1, title: "Backend Engineer", location: "Home based - EMEA"),
            .init(id: 2, title: "Frontend Engineer", location: "Home Based - Americas"),
        ])
        _ = try await harness.watcher.checkNow()
        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["1"])

        try await harness.watcher.setLocationFilter(filter(.anyRemote))

        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["1", "2"])
    }

    @Test func aNewPostingOutsideTheHomeRegionSendsNoNotification() async throws {
        let harness = Harness(canonicalLists: [.init(id: 1, title: "Backend Engineer", location: "EMEA")])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([
            .init(id: 1, title: "Backend Engineer", location: "EMEA"),
            .init(id: 2, title: "Frontend Engineer", location: "USA (Remote)"),
        ])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.isEmpty)
        #expect(result.notifications.isEmpty)
    }

    @Test func theLocationFilterSurvivesARelaunch() async throws {
        let harness = Harness(canonicalLists: [])
        #expect(try await harness.watcher.locationFilter() == .default)
        let berlin = filter(.anyRemote, home: HomeRegion(country: "Germany", city: "Berlin", regions: ["Europe"]),
                            countsNoStatedLocation: false)

        try await harness.watcher.setLocationFilter(berlin)

        #expect(try await harness.relaunched().locationFilter() == berlin)
    }
}
