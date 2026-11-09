import Foundation
import Testing
import WatcherCore

private let anyRemote = LocationFilter(option: .anyRemote, homeRegion: .default, countsNoStatedLocation: true)
private let noStatedLocationOff = LocationFilter(option: .openToMyRegion, homeRegion: .default, countsNoStatedLocation: false)

/// A harness whose seeded remote-jobs board answers `bodies` at `urls`, after one Check.
private func checked(_ bodies: [Data], at urls: [URL]) async throws -> Harness {
    let harness = Harness(canonicalLists: [])
    for (url, body) in zip(urls, bodies) {
        harness.transport.answer(url, with: .ok(body))
    }
    let result = try await harness.watcher.checkNow()
    #expect(result.sourcesNotRead.isEmpty)
    #expect(result.notifications.isEmpty, "the first read is the Baseline")
    return harness
}

/// The Matches from one remote-jobs board.
private func boardMatches(_ name: String, in harness: Harness) async throws -> [Match] {
    let source = try #require(try await harness.watcher.sources().first { $0.source.name == name })
    return try await harness.watcher.matches().filter { $0.posting.sourceID == source.id }
}

/// A Himalayas search response in the documented shape, for hand-written cases.
private func himalayasResponse(_ jobs: [(guid: String, title: String, countries: [String])]) -> Data {
    let list: [[String: Any]] = jobs.map { job in
        [
            "guid": "https://himalayas.app/companies/acme/jobs/\(job.guid)",
            "title": job.title,
            "companyName": "Acme",
            "locationRestrictions": job.countries,
            "timezoneRestrictions": [],
            "applicationLink": "https://himalayas.app/companies/acme/jobs/\(job.guid)?utm_source=api",
            "pubDate": 1_794_142_810,
        ]
    }
    return try! JSONSerialization.data(withJSONObject: ["offset": 0, "limit": 20, "totalCount": jobs.count, "jobs": list])
}

/// Real responses from the five remote-jobs boards, recorded by the owner on 2026-11-08, and
/// ticket 06's tests. After re-capturing, update the pinned values.
@Suite("Remote-jobs boards")
struct RemoteJobBoardTests {
    // MARK: Recorded responses

    @Test func weWorkRemotelysProgrammingFeeds() async throws {
        let files = [
            "wwr-full-stack-programming.rss", "wwr-back-end-programming.rss", "wwr-front-end-programming.rss",
            "wwr-programming.rss", "wwr-devops-sysadmin.rss",
        ]
        let harness = try await checked(try files.map(fixture), at: weWorkRemotelyURLs)

        // 183 items, 25 of them in two feeds: 158 Postings, 82 passing the Role Filter.
        let matches = try await boardMatches("We Work Remotely", in: harness)
        #expect(matches.count == 66)
        #expect(Set(matches.map { $0.posting.postingID }).count == 66)
        let backend = try #require(matches.first { $0.posting.postingID.hasSuffix("/duckduckgo-senior-backend-engineer") })
        #expect(backend.posting.postingID == "https://weworkremotely.com/remote-jobs/duckduckgo-senior-backend-engineer")
        #expect(backend.posting.title == "Senior Backend Engineer")
        #expect(backend.posting.company == "DuckDuckGo")
        #expect(backend.posting.locations == ["Anywhere in the World"])
        #expect(backend.posting.url == URL(string: "https://weworkremotely.com/remote-jobs/duckduckgo-senior-backend-engineer"))
        #expect(matches.contains { $0.posting.locations == ["EMEA Only"] })

        let ids = Set(matches.map { $0.posting.postingID })
        #expect(!ids.contains("https://weworkremotely.com/remote-jobs/gitlab-backend-engineer-knowledge-graph"),
                "its countries are Canada and the US")
        #expect(!ids.contains("https://weworkremotely.com/remote-jobs/lemon-io-senior-vue-developer-1"),
                "73 countries, none of them Ghana")

        try await harness.watcher.setLocationFilter(anyRemote)
        let remote = try await boardMatches("We Work Remotely", in: harness)
        #expect(remote.count == 82)
        let gitlab = try #require(remote.first { $0.posting.postingID.hasSuffix("/gitlab-backend-engineer-knowledge-graph") })
        #expect(gitlab.posting.locations == ["Canada", "United States of America"])
        #expect(gitlab.posting.location == "Canada and United States of America")
        let lemon = try #require(remote.first { $0.posting.postingID.hasSuffix("/lemon-io-senior-vue-developer-1") })
        #expect(lemon.posting.locations.count == 73)
        #expect(lemon.posting.locations.contains("Bosnia and Herzegovina"))
        #expect(lemon.posting.location == "Andorra, Albania, Argentina and 70 more")
    }

    @Test func remoteOKsDevFeed() async throws {
        let harness = try await checked([try fixture("remoteok-dev.json")], at: [remoteOKURL])

        // 99 jobs after the legal notice, 25 passing the Role Filter, 16 of them with no stated
        // location.
        let matches = try await boardMatches("Remote OK", in: harness)
        #expect(matches.count == 16)
        let developer = try #require(matches.first { $0.posting.postingID == "1137701" })
        #expect(developer.posting.title == "AI Developer")
        #expect(developer.posting.company == "Salvo Software")
        #expect(developer.posting.locations.isEmpty)
        #expect(developer.posting.url == URL(string: "https://remoteOK.com/remote-jobs/remote-ai-developer-salvo-software-1137701"))
        #expect(matches.contains { $0.posting.company == "Sotheby’s" }, "misread UTF-8 is put right")
        #expect(!matches.contains { $0.posting.postingID == "1137687" }, "Boston")

        try await harness.watcher.setLocationFilter(noStatedLocationOff)
        #expect(try await boardMatches("Remote OK", in: harness).isEmpty)

        try await harness.watcher.setLocationFilter(anyRemote)
        let remote = try await boardMatches("Remote OK", in: harness)
        #expect(remote.count == 25)
        let boston = try #require(remote.first { $0.posting.postingID == "1137687" })
        #expect(boston.posting.title == "Senior Staff Infrastructure & Security Engineer")
        #expect(boston.posting.locations == ["Boston"])
    }

    @Test func remotivesSoftwareDevelopmentCategory() async throws {
        let harness = try await checked([try fixture("remotive-software-development.json")], at: [remotiveURL])

        let matches = try await boardMatches("Remotive", in: harness)
        #expect(matches.map { $0.posting.postingID } == ["2091045", "2091165", "2091158"])
        let fullStack = try #require(matches.first { $0.posting.postingID == "2091165" })
        #expect(fullStack.posting.title == "Full-Stack Developer")
        #expect(fullStack.posting.company == "Fluence International, Inc.")
        #expect(fullStack.posting.locations == ["Worldwide"])
        #expect(fullStack.posting.url == URL(string: "https://remotive.com/remote-jobs/software-development/full-stack-developer-2091165"))

        try await harness.watcher.setLocationFilter(anyRemote)
        let remote = try await boardMatches("Remotive", in: harness)
        let backend = try #require(remote.first { $0.posting.postingID == "2091135" })
        #expect(backend.posting.locations == ["Europe", "USA", "Canada", "Australia", "Singapore", "Mexico", "Saudi Arabia"])
        #expect(backend.posting.location == "Europe, USA, Canada, Australia, Singapore, Mexico, Saudi Arabia")
    }

    @Test func himalayasRolesOpenToGhana() async throws {
        let pages = [try fixture("himalayas-ghana-engineer-1.json")] + Array(repeating: Data(#"{"jobs": []}"#.utf8), count: 4)
        let harness = try await checked(pages, at: himalayasURLs())

        let matches = try await boardMatches("Himalayas", in: harness)
        #expect(matches.count == 14)
        let engineer = try #require(matches.first { $0.posting.title == "Software Engineer, AI Coding Tasks (Contract)" })
        #expect(engineer.posting.postingID == "https://himalayas.app/companies/askable/jobs/software-engineer-ai-coding-tasks-contract")
        #expect(engineer.posting.company == "Askable")
        #expect(engineer.posting.locations == ["Worldwide"], "no location restrictions")
        #expect(engineer.posting.url == URL(string: "https://himalayas.app/companies/askable/jobs/software-engineer-ai-coding-tasks-contract?utm_source=api"))
        let frontend = try #require(matches.first { $0.posting.title == "Senior Frontend Engineer - 100% Remote - EMEA" })
        #expect(frontend.posting.locations.count == 148)
        #expect(frontend.posting.locations.contains("Ghana"))
        #expect(frontend.posting.location == "Afghanistan, Albania, Algeria and 145 more")
    }

    @Test func jobicysEngineeringIndustry() async throws {
        let harness = try await checked([try fixture("jobicy-engineering.json")], at: [jobicyURL])

        // 100 jobs, 74 passing the Role Filter, most of them limited to the Americas or Europe.
        let matches = try await boardMatches("Jobicy", in: harness)
        #expect(matches.count == 13)
        let identity = try #require(matches.first { $0.posting.postingID == "159594" })
        #expect(identity.posting.title == "Staff Software Engineer for Identity Management (Go/Golang)")
        #expect(identity.posting.company == "Canonical")
        #expect(identity.posting.locations == ["EMEA", "LATAM", "Canada", "USA"])
        #expect(identity.posting.location == "EMEA, LATAM, Canada and 1 more")
        #expect(identity.posting.url == URL(string: "https://jobicy.com/jobs/159594-staff-software-engineer-for-identity-management-go-golang"))
        #expect(!matches.contains { $0.posting.postingID == "159827" }, "USA")

        try await harness.watcher.setLocationFilter(anyRemote)
        #expect(try await boardMatches("Jobicy", in: harness).count == 74)
    }

    // MARK: Structured locations

    @Test func aHimalayasRoleRestrictedToTheUSIsRejectedAndAWorldwideOneAccepted() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(himalayasURLs()[0], with: .ok(himalayasResponse([
            ("us-backend", "Backend Engineer", ["United States"]),
            ("worldwide-backend", "Backend Engineer", []),
            ("emea-frontend", "Frontend Engineer", ["Germany", "Ghana", "Kenya"]),
            ("sa-frontend", "Frontend Engineer", ["South Africa"]),
        ])))

        _ = try await harness.watcher.checkNow()

        let ids = try await boardMatches("Himalayas", in: harness).map { $0.posting.postingID }
        #expect(ids == [
            "https://himalayas.app/companies/acme/jobs/worldwide-backend",
            "https://himalayas.app/companies/acme/jobs/emea-frontend",
        ])
    }

    @Test func remotivesCandidateLocationDrivesTheLocationFilter() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(remotiveURL, with: .ok(Data(#"""
        {"job-count": 3, "jobs": [
          {"id": 1, "url": "https://remotive.com/remote-jobs/software-development/a-1", "title": "Backend Engineer",
           "company_name": "Acme", "candidate_required_location": "USA"},
          {"id": 2, "url": "https://remotive.com/remote-jobs/software-development/b-2", "title": "Backend Engineer",
           "company_name": "Acme", "candidate_required_location": "Americas, EMEA"},
          {"id": 3, "url": "https://remotive.com/remote-jobs/software-development/c-3", "title": "Backend Engineer",
           "company_name": "Acme", "candidate_required_location": "Worldwide"}
        ]}
        """#.utf8)))

        _ = try await harness.watcher.checkNow()

        #expect(try await boardMatches("Remotive", in: harness).map { $0.posting.postingID } == ["2", "3"])
    }

    @Test func jobicysGeoDrivesTheLocationFilter() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(jobicyURL, with: .ok(Data(#"""
        {"success": true, "jobs": [
          {"id": 1, "url": "https://jobicy.com/jobs/1-a", "jobTitle": "Backend Engineer", "companyName": "Acme &amp; Co",
           "jobGeo": "USA"},
          {"id": 2, "url": "https://jobicy.com/jobs/2-b", "jobTitle": "Backend Engineer", "companyName": "Acme &amp; Co",
           "jobGeo": "Canada,  EMEA"},
          {"id": 3, "url": "https://jobicy.com/jobs/3-c", "jobTitle": "Backend Engineer", "companyName": "Acme &amp; Co",
           "jobGeo": "Anywhere"}
        ]}
        """#.utf8)))

        _ = try await harness.watcher.checkNow()

        let matches = try await boardMatches("Jobicy", in: harness)
        #expect(matches.map { $0.posting.postingID } == ["2", "3"])
        #expect(matches.first?.posting.locations == ["Canada", "EMEA"])
        #expect(matches.first?.posting.company == "Acme & Co")
    }

    @Test func weWorkRemotelysCountriesNarrowItsRegion() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(weWorkRemotelyURLs[0], with: .ok(Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0"><channel><title>WWR</title>
          <item><title>Acme: Backend Engineer</title><region>Anywhere in the World</region><country></country>
            <guid>https://weworkremotely.com/remote-jobs/acme-1</guid><link>https://weworkremotely.com/remote-jobs/acme-1</link></item>
          <item><title>Acme: Frontend Engineer</title><region>Anywhere in the World</region>
            <country>🇨🇦 Canada and 🇺🇸 United States of America</country>
            <guid>https://weworkremotely.com/remote-jobs/acme-2</guid><link>https://weworkremotely.com/remote-jobs/acme-2</link></item>
          <item><title>Acme: Mobile Developer</title><region>Anywhere in the World</region>
            <country>🇧🇦 Bosnia and Herzegovina, 🇬🇭 Ghana, and 🇰🇪 Kenya</country>
            <guid>https://weworkremotely.com/remote-jobs/acme-3</guid><link>https://weworkremotely.com/remote-jobs/acme-3</link></item>
          <item><title>Acme: Platform Engineer</title><region>USA Only</region>
            <link>https://weworkremotely.com/remote-jobs/acme-4</link></item>
        </channel></rss>
        """.utf8)))

        _ = try await harness.watcher.checkNow()

        let matches = try await boardMatches("We Work Remotely", in: harness)
        #expect(matches.map { $0.posting.title } == ["Backend Engineer", "Mobile Developer"])
        #expect(matches.last?.posting.locations == ["Bosnia and Herzegovina", "Ghana", "Kenya"])
        #expect(matches.allSatisfy { $0.posting.company == "Acme" })

        try await harness.watcher.setLocationFilter(anyRemote)
        let platform = try #require(try await boardMatches("We Work Remotely", in: harness).last)
        #expect(platform.posting.postingID == "https://weworkremotely.com/remote-jobs/acme-4", "keyed by link without a guid")
        #expect(platform.posting.locations == ["USA Only"])
    }

    @Test func himalayasIsSearchedForTheHomeRegionsCountry() async throws {
        let harness = Harness(canonicalLists: [])
        for url in himalayasURLs(country: "Kenya") {
            harness.transport.answer(url, with: emptyJobsList)
        }
        try await harness.watcher.setLocationFilter(LocationFilter(
            option: .openToMyRegion, homeRegion: HomeRegion(country: "Kenya", city: "Nairobi", regions: ["Africa"]),
            countsNoStatedLocation: true))

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.isEmpty)
        let sent = Set(harness.transport.sent.map(\.url))
        #expect(sent.isSuperset(of: himalayasURLs(country: "Kenya")))
        #expect(sent.isDisjoint(with: himalayasURLs(country: "Ghana")))
    }

    // MARK: Reading several feeds

    @Test func aJobInTwoWeWorkRemotelyFeedsIsOnePosting() async throws {
        let item = """
        <item><title>Acme: Backend Engineer</title><region>Anywhere in the World</region>
          <guid>https://weworkremotely.com/remote-jobs/acme-1</guid><link>https://weworkremotely.com/remote-jobs/acme-1</link></item>
        """
        let feed = Data(#"<?xml version="1.0"?><rss version="2.0"><channel>\#(item)</channel></rss>"#.utf8)
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(weWorkRemotelyURLs[0], with: .ok(feed))
        harness.transport.answer(weWorkRemotelyURLs[3], with: .ok(feed))

        _ = try await harness.watcher.checkNow()

        #expect(try await boardMatches("We Work Remotely", in: harness).count == 1)
    }

    @Test func aSourceIsReadOnlyWhenEveryOneOfItsFeedsIs() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(weWorkRemotelyURLs[0], with: .ok(Data("""
        <?xml version="1.0"?><rss version="2.0"><channel>
          <item><title>Acme: Backend Engineer</title><region>Anywhere in the World</region>
            <guid>https://weworkremotely.com/remote-jobs/acme-1</guid><link>https://weworkremotely.com/remote-jobs/acme-1</link></item>
        </channel></rss>
        """.utf8)))
        _ = try await harness.watcher.checkNow()
        harness.transport.answer(weWorkRemotelyURLs[2], with: .response(status: 503, body: Data()))

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.map { $0.source.name } == ["We Work Remotely"])
        #expect(result.sourcesNotRead.first?.reason == .status(503))
        let kept = try #require(try await boardMatches("We Work Remotely", in: harness).first)
        #expect(!kept.isClosed, "a partial read doesn't close the other feeds' Postings")
    }

    // MARK: Fetch Allowance

    @Test func eachSourceKindReportsItsFetchAllowance() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.addSource(fromLink: "https://jobs.lever.co/acme")

        let allowances = try await harness.watcher.sources().map { ($0.source.kind.name, $0.source.kind.fetchAllowance?.interval) }

        let byKind = Dictionary(allowances, uniquingKeysWith: { first, _ in first })
        #expect(byKind["Remotive"] == 6 * 60 * 60)
        #expect(byKind["Jobicy"] == 60 * 60)
        for kind in ["Greenhouse", "Ashby", "Lever", "We Work Remotely", "Remote OK", "Himalayas", "Hacker News “Who is hiring”"] {
            #expect(byKind[kind] == .some(nil), "\(kind) states no Fetch Allowance")
        }
        #expect(SourceKind.remotive.fetchAllowance?.description == "once every 6 hours")
        #expect(SourceKind.jobicy.fetchAllowance?.description == "once an hour")
    }

    // MARK: Seeding and adding back

    @Test func aStoreFromTicket05GetsTheRemoteJobBoardsButNotARemovedCompanyBoard() async throws {
        let earlier = Harness(canonicalLists: [])
        let supabase = try #require(try await earlier.watcher.sources().first { $0.source.name == "Supabase" })
        try await earlier.watcher.removeSource(supabase.id)
        var old = try await earlier.store.load()
        let remoteJobBoards: Set<String> = [
            "We Work Remotely", "Remote OK", "Remotive", "Himalayas", "Jobicy", "Hacker News “Who is hiring”",
        ]
        old.sources.removeAll { remoteJobBoards.contains($0.source.name) }
        old.seededSources = []
        let store = FakeStore()
        try await store.save(old)

        let harness = Harness(canonical: .ok(GreenhouseResponse.body([])), store: store)
        let names = try await harness.watcher.sources().map { $0.source.name }

        #expect(names == [
            "Canonical", "Zapier", "Oyster", "PostHog", "Automattic", "Wikimedia", "Sourcegraph",
            "We Work Remotely", "Remote OK", "Remotive", "Himalayas", "Jobicy", "Hacker News “Who is hiring”",
        ])
    }

    @Test func aRemovedRemoteJobBoardStaysRemovedAndCanBeAddedBackByLink() async throws {
        let harness = Harness(canonicalLists: [])
        let jobicy = try #require(try await harness.watcher.sources().first { $0.source.name == "Jobicy" })
        try await harness.watcher.removeSource(jobicy.id)
        #expect(try await harness.relaunched().sources().contains { $0.source.name == "Jobicy" } == false)

        let added = try await harness.watcher.addSource(fromLink: "https://jobicy.com/jobs/159594-staff-engineer")

        #expect(added.source == jobicy.source)
        #expect(added.readFailure == nil)
        await #expect(throws: AddSourceError.alreadyAdded(jobicy.source)) {
            try await harness.watcher.addSource(fromLink: "https://www.jobicy.com")
        }
    }

    @Test("Links to the remote-jobs boards are recognised", arguments: [
        ("https://weworkremotely.com/categories/remote-full-stack-programming-jobs", SourceKind.weWorkRemotely),
        ("https://remoteok.com/remote-dev-jobs", .remoteOK),
        ("https://remotive.com/remote-jobs/software-development", .remotive),
        ("https://himalayas.app/jobs", .himalayas),
        ("https://www.jobicy.com/jobs", .jobicy),
    ])
    func remoteJobBoardLinksAreRecognised(link: String, kind: SourceKind) async throws {
        let harness = Harness(canonicalLists: [])
        let existing = try #require(try await harness.watcher.sources().first { $0.source.kind == kind })

        await #expect(throws: AddSourceError.alreadyAdded(existing.source)) {
            try await harness.watcher.addSource(fromLink: link)
        }
    }

    @Test func aRemoteJobBoardsPostingOpensItsOriginalURL() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(jobicyURL, with: .ok(Data(#"""
        {"jobs": [{"id": 1, "url": "https://jobicy.com/jobs/1-backend-engineer", "jobTitle": "Backend Engineer",
                   "companyName": "Acme", "jobGeo": "Anywhere"}]}
        """#.utf8)))
        _ = try await harness.watcher.checkNow()
        harness.transport.answer(jobicyURL, with: .ok(Data(#"""
        {"jobs": [{"id": 1, "url": "https://jobicy.com/jobs/1-backend-engineer", "jobTitle": "Backend Engineer",
                   "companyName": "Acme", "jobGeo": "Anywhere"},
                  {"id": 2, "url": "https://jobicy.com/jobs/2-frontend-engineer", "jobTitle": "Frontend Engineer",
                   "companyName": "Acme", "jobGeo": "Anywhere"}]}
        """#.utf8)))

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.map { $0.posting.url } == [URL(string: "https://jobicy.com/jobs/2-frontend-engineer")])
        #expect(result.notifications.count == 1)
    }
}
