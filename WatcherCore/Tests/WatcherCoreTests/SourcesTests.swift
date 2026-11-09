import Foundation
import Testing
import WatcherCore

/// The kind and token a pasted link was added as.
private func addedKind(from link: String) async throws -> SourceKind {
    let harness = Harness(canonicalLists: [])
    return try await harness.watcher.addSource(fromLink: link).source.kind
}

/// Spec stories 2–7 and ticket 05's tests.
@Suite("Sources")
struct SourcesTests {
    // MARK: Seeding

    @Test func theRecommendedSourcesAreSeededOnFirstRun() async throws {
        let harness = Harness(canonicalLists: [])

        let sources = try await harness.watcher.sources()

        #expect(sources.map(\.source.name) == [
            "Canonical", "Supabase", "Zapier", "Oyster", "PostHog", "Automattic", "Wikimedia", "Sourcegraph",
            "We Work Remotely", "Remote OK", "Remotive", "Himalayas", "Jobicy", "Hacker News “Who is hiring”",
        ])
        #expect(sources.map(\.source.kind) == [
            .greenhouse(boardToken: "canonical"), .ashby(boardName: "supabase"), .ashby(boardName: "zapier"),
            .ashby(boardName: "oyster"), .ashby(boardName: "posthog"), .greenhouse(boardToken: "automatticcareers"),
            .greenhouse(boardToken: "wikimedia"), .greenhouse(boardToken: "sourcegraph91"),
            .weWorkRemotely, .remoteOK, .remotive, .himalayas, .jobicy, .hackerNews,
        ])
        #expect(sources.allSatisfy { $0.isOn && $0.lastSuccessfulRead == nil })
    }

    @Test func eachSourceHasItsPublicJobsPage() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.addSource(fromLink: "https://api.lever.co/v0/postings/acme?mode=json")

        let pages = try await harness.watcher.sources().map(\.source.kind.pageURL.absoluteString)

        #expect(pages == [
            "https://job-boards.greenhouse.io/canonical", "https://jobs.ashbyhq.com/supabase",
            "https://jobs.ashbyhq.com/zapier", "https://jobs.ashbyhq.com/oyster", "https://jobs.ashbyhq.com/posthog",
            "https://job-boards.greenhouse.io/automatticcareers", "https://job-boards.greenhouse.io/wikimedia",
            "https://job-boards.greenhouse.io/sourcegraph91",
            "https://weworkremotely.com/categories/remote-full-stack-programming-jobs",
            "https://remoteok.com/remote-dev-jobs", "https://remotive.com/remote-jobs/software-development",
            "https://himalayas.app/jobs", "https://jobicy.com/jobs",
            "https://news.ycombinator.com/submitted?id=whoishiring", "https://jobs.lever.co/acme",
        ])
    }

    @Test func seedingHappensOnFirstRunOnly() async throws {
        let harness = Harness(canonicalLists: [])
        let supabase = try #require(try await harness.watcher.sources().first { $0.source.name == "Supabase" })

        try await harness.watcher.removeSource(supabase.id)

        let afterRelaunch = try await harness.relaunched().sources()
        #expect(afterRelaunch.count == seededSourceCount - 1)
        #expect(!afterRelaunch.contains { $0.source.name == "Supabase" })
    }

    @Test func aCheckReadsEverySeededSource() async throws {
        let harness = Harness(canonicalLists: [])

        let result = try await harness.watcher.checkNow()

        #expect(Set(harness.transport.sent.map(\.url)) == Set(seededSourceURLs))
        #expect(result.sourcesNotRead.isEmpty)
    }

    // MARK: Adding by link

    @Test("Greenhouse, Lever and Ashby links are recognised", arguments: [
        ("https://boards.greenhouse.io/acme", SourceKind.greenhouse(boardToken: "acme")),
        ("https://boards.greenhouse.io/acme/jobs/4012345", .greenhouse(boardToken: "acme")),
        ("https://job-boards.greenhouse.io/acme/jobs/4012345?gh_src=abc", .greenhouse(boardToken: "acme")),
        ("https://boards.greenhouse.io/embed/job_board?for=acme&b=https://acme.com", .greenhouse(boardToken: "acme")),
        ("https://boards-api.greenhouse.io/v1/boards/acme/jobs?content=true", .greenhouse(boardToken: "acme")),
        ("boards.greenhouse.io/acme", .greenhouse(boardToken: "acme")),
        ("https://jobs.lever.co/acme", .lever(site: "acme")),
        ("https://jobs.lever.co/acme/7e10ea46-2b9e-4d5c-9f0a-1f2e3d4c5b6a", .lever(site: "acme")),
        ("https://jobs.lever.co/acme/7e10ea46-2b9e-4d5c-9f0a-1f2e3d4c5b6a/apply", .lever(site: "acme")),
        ("https://api.lever.co/v0/postings/acme?mode=json", .lever(site: "acme")),
        ("https://jobs.ashbyhq.com/acme", .ashby(boardName: "acme")),
        ("https://jobs.ashbyhq.com/acme/3b5d54ca-741b-45ac-bd3f-31605a0d3541/application", .ashby(boardName: "acme")),
        ("https://api.ashbyhq.com/posting-api/job-board/acme", .ashby(boardName: "acme")),
        ("  https://jobs.ashbyhq.com/duck-duck-go  ", .ashby(boardName: "duck-duck-go")),
    ])
    func linkIsRecognised(link: String, kind: SourceKind) async throws {
        #expect(try await addedKind(from: link) == kind)
    }

    @Test("Other links are refused with the supported kinds", arguments: [
        "https://www.linkedin.com/jobs/view/123456",
        "https://apply.workable.com/acme/",
        "https://acme.com/careers",
        "https://boards.greenhouse.io/",
        "https://jobs.lever.co",
        "https://api.lever.co/v1/postings/acme",
        "not a link at all",
        "",
    ])
    func otherLinksAreRefused(link: String) async throws {
        let harness = Harness(canonicalLists: [])

        await #expect(throws: AddSourceError.unsupportedLink) {
            try await harness.watcher.addSource(fromLink: link)
        }
        #expect(AddSourceError.unsupportedLink.message.contains("Greenhouse, Lever and Ashby"))
        #expect(try await harness.watcher.sources().count == seededSourceCount)
    }

    @Test func aSourceAddedByLinkIsNamedFromItsToken() async throws {
        let harness = Harness(canonicalLists: [])

        let source = try await harness.watcher.addSource(fromLink: "https://jobs.ashbyhq.com/duck-duck-go").source

        #expect(source.name == "Duck Duck Go")
        #expect(try await harness.watcher.sources().last?.source == source)
    }

    @Test("Adding a Source that already exists is refused", arguments: [
        "https://boards.greenhouse.io/canonical/jobs/123",
        "https://boards.greenhouse.io/Canonical",
        "https://jobs.ashbyhq.com/supabase",
    ])
    func duplicateIsRefused(link: String) async throws {
        let harness = Harness(canonicalLists: [])
        let existing = try await harness.watcher.sources()

        await #expect(throws: AddSourceError.self) {
            try await harness.watcher.addSource(fromLink: link)
        }
        #expect(try await harness.watcher.sources() == existing)
    }

    @Test func theDuplicateMessageNamesTheSource() async throws {
        let harness = Harness(canonicalLists: [])

        do {
            _ = try await harness.watcher.addSource(fromLink: "https://boards.greenhouse.io/canonical")
            Issue.record("expected the duplicate to be refused")
        } catch let error as AddSourceError {
            #expect(error.message == "Canonical (Greenhouse) is already a Source.")
        }
    }

    @Test func anAddedSourceIsReadStraightAwayAndThatReadIsItsBaseline() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(leverURL("acme"), with: .ok(Data(#"""
        [{"id": "a1", "text": "Backend Engineer", "hostedUrl": "https://jobs.lever.co/acme/a1",
          "categories": {"location": "Remote - EMEA", "allLocations": ["Remote - EMEA"]}, "workplaceType": "remote"}]
        """#.utf8)))

        let added = try await harness.watcher.addSource(fromLink: "https://jobs.lever.co/acme")

        #expect(added.readFailure == nil)
        let match = try #require(try await harness.watcher.matches().first)
        #expect(match.posting.company == "Acme")
        #expect(match.posting.postingID == "a1")
        #expect(match.isRead)
        #expect(try await harness.watcher.sources().last?.lastSuccessfulRead == harness.clock.now())
        #expect(try await harness.watcher.checkNow().notifications.isEmpty)
    }

    @Test func anAddedSourceWhoseFirstReadFailsIsKeptAndBaselinedLater() async throws {
        let harness = Harness(canonicalLists: [])

        let added = try await harness.watcher.addSource(fromLink: "https://jobs.lever.co/acme")

        #expect(added.readFailure?.reason == .status(404))
        #expect(try await harness.watcher.sources().last?.source.name == "Acme")
        harness.transport.answer(leverURL("acme"), with: .ok(Data(#"""
        [{"id": "a1", "text": "Backend Engineer", "hostedUrl": "https://jobs.lever.co/acme/a1",
          "categories": {"location": "EMEA", "allLocations": ["EMEA"]}, "workplaceType": "remote"}]
        """#.utf8)))
        #expect(try await harness.watcher.checkNow().notifications.isEmpty)
        #expect(try await harness.watcher.matches().first?.isRead == true)
    }

    @Test("EU-hosted Lever and Greenhouse links get their own message", arguments: [
        "https://jobs.eu.lever.co/acme", "https://job-boards.eu.greenhouse.io/acme/jobs/123",
    ])
    func euHostedLinksAreRefused(link: String) async throws {
        let harness = Harness(canonicalLists: [])

        await #expect(throws: AddSourceError.euHosted) {
            try await harness.watcher.addSource(fromLink: link)
        }
    }

    // MARK: Turning off and removing

    @Test func aTurnedOffSourceIsSkippedByChecksAndKeepsItsHistory() async throws {
        let harness = Harness(canonicalLists: [.init(id: 101, title: "Backend Engineer", location: "EMEA")])
        _ = try await harness.watcher.checkNow()
        let canonical = try #require(try await harness.watcher.sources().first)

        try await harness.watcher.setSource(canonical.id, isOn: false)
        harness.canonicalLists([])
        let sentBefore = harness.transport.sent.count
        _ = try await harness.watcher.checkNow()

        let sentDuringCheck = harness.transport.sent.dropFirst(sentBefore).map(\.url)
        #expect(!sentDuringCheck.contains(canonicalBoardURL))
        #expect(sentDuringCheck.count == seededSourceURLs.count - 1)
        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.postingID) == ["101"])
        #expect(!matches[0].isClosed)
        #expect(try await harness.watcher.sources().first?.isOn == false)
    }

    @Test func turningASourceBackOnReadsItAgain() async throws {
        let harness = Harness(canonicalLists: [])
        let canonical = try #require(try await harness.watcher.sources().first)
        try await harness.watcher.setSource(canonical.id, isOn: false)

        try await harness.watcher.setSource(canonical.id, isOn: true)
        _ = try await harness.watcher.checkNow()

        #expect(harness.transport.sent.map(\.url).contains(canonicalBoardURL))
    }

    @Test func removingASourceRemovesItsMatchesAndAddingItAgainRecordsANewBaseline() async throws {
        let harness = Harness(canonicalLists: [.init(id: 101, title: "Backend Engineer", location: "EMEA")])
        _ = try await harness.watcher.checkNow()
        let canonical = try #require(try await harness.watcher.sources().first)

        try await harness.watcher.removeSource(canonical.id)
        #expect(try await harness.watcher.matches().isEmpty)

        _ = try await harness.watcher.addSource(fromLink: "https://boards.greenhouse.io/canonical")
        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["101"])
        #expect(try await harness.watcher.checkNow().notifications.isEmpty)
    }

    // MARK: Upgrading

    @Test func aStoreFromBeforeSourcesWereStoredKeepsCanonicalsBaseline() async throws {
        let backend = GreenhouseResponse.Job(id: 101, title: "Backend Engineer", location: "EMEA")
        let earlier = Harness(canonicalLists: [backend])
        _ = try await earlier.watcher.checkNow()
        var old = try await earlier.store.load()
        old.sources = []
        old.hasSeededSources = false
        old.seededSources = []
        let store = FakeStore()
        try await store.save(old)
        let harness = Harness(canonical: .ok(GreenhouseResponse.body([backend])), store: store)

        let result = try await harness.watcher.checkNow()

        #expect(result.notifications.isEmpty)
        #expect(try await harness.watcher.sources().count == seededSourceCount)
        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["101"])
    }

    // MARK: Counts

    @Test func eachSourceCountsItsOpenPostingsAndMatches() async throws {
        let harness = Harness(canonicalLists: [
            .init(id: 101, title: "Backend Engineer", location: "EMEA"),
            .init(id: 102, title: "Frontend Engineer", location: "Home Based - Americas"),
            .init(id: 103, title: "Accountant", location: "EMEA"),
        ])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([
            .init(id: 102, title: "Frontend Engineer", location: "Home Based - Americas"),
            .init(id: 103, title: "Accountant", location: "EMEA"),
        ])
        _ = try await harness.watcher.checkNow()

        let counts = try await harness.watcher.sourceCounts()

        #expect(counts.count == seededSourceCount)
        let canonical = try #require(counts.first)
        #expect(canonical.openPostings == 2, "101 is closed")
        #expect(canonical.matches == 1, "the closed Backend Engineer is still in the list")
        #expect(counts.dropFirst().allSatisfy { $0.openPostings == 0 && $0.matches == 0 })
        let sourceIDs = try await harness.watcher.sources().map { $0.id }
        #expect(counts.map { $0.sourceID } == sourceIDs)
    }

    // MARK: Last successful read

    @Test func aSuccessfulReadIsRememberedAndAFailedOneIsNot() async throws {
        let harness = Harness(canonicalLists: [])
        _ = try await harness.watcher.checkNow()
        let firstRead = harness.clock.now()
        harness.clock.advance(by: 3600)
        harness.transport.answer(canonicalBoardURL, with: .response(status: 503, body: Data()))

        _ = try await harness.watcher.checkNow()

        let sources = try await harness.watcher.sources()
        #expect(sources[0].lastSuccessfulRead == firstRead)
        #expect(sources[1].lastSuccessfulRead == harness.clock.now())
    }

    // MARK: Lever and Ashby locations

    @Test func aLeverRemoteFlagCountsUnderAnyRemote() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(leverURL("acme"), with: .ok(Data(#"""
        [{"id": "r", "text": "Backend Engineer", "hostedUrl": "https://jobs.lever.co/acme/r",
          "categories": {"location": "Irvine, CA", "allLocations": ["Irvine, CA"]}, "workplaceType": "remote"},
         {"id": "o", "text": "Frontend Engineer", "hostedUrl": "https://jobs.lever.co/acme/o",
          "categories": {"location": "Irvine, CA", "allLocations": ["Irvine, CA"]}, "workplaceType": "onsite"}]
        """#.utf8)))
        _ = try await harness.watcher.addSource(fromLink: "https://jobs.lever.co/acme")

        #expect(try await harness.watcher.matches().isEmpty, "Irvine, CA isn't open to the Home Region")
        try await harness.watcher.setLocationFilter(
            LocationFilter(option: .anyRemote, homeRegion: .default, countsNoStatedLocation: true))

        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.postingID) == ["r"])
        #expect(matches.first?.posting.location == "Irvine, CA · Remote")
    }

    @Test func ashbySecondaryLocationsCountAndUnlistedJobsAreSkipped() async throws {
        let harness = Harness(canonicalLists: [])
        harness.transport.answer(ashbyURL("zapier"), with: .ok(Data(#"""
        {"apiVersion": "1", "jobs": [
          {"title": "Backend Engineer", "jobUrl": "https://jobs.ashbyhq.com/zapier/1", "location": "NAMER",
           "secondaryLocations": [{"location": "EMEA", "address": {}}], "isRemote": true, "isListed": true},
          {"title": "Frontend Engineer", "jobUrl": "https://jobs.ashbyhq.com/zapier/2", "location": "EMEA",
           "secondaryLocations": [], "isRemote": true, "isListed": false}
        ]}
        """#.utf8)))

        _ = try await harness.watcher.checkNow()

        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.postingID) == ["https://jobs.ashbyhq.com/zapier/1"])
        #expect(matches.first?.posting.locations == ["NAMER", "EMEA"])
        #expect(matches.first?.posting.location == "NAMER / EMEA")
        #expect(matches.first?.posting.company == "Zapier")
    }
}
