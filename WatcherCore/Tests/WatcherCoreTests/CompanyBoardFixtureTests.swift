import Foundation
import Testing
import WatcherCore

private let anyRemote = LocationFilter(option: .anyRemote, homeRegion: .default, countsNoStatedLocation: true)

/// A harness where `url` answers with the recorded `fixtureName`, after adding `link` when it
/// isn't a seeded board, and one Check has run.
private func checked(_ fixtureName: String, at url: URL, adding link: String? = nil) async throws -> Harness {
    let harness = Harness(canonicalLists: [])
    harness.transport.answer(url, with: .ok(try fixture(fixtureName)))
    if let link {
        #expect(try await harness.watcher.addSource(fromLink: link).readFailure == nil)
    }
    let result = try await harness.watcher.checkNow()
    #expect(result.sourcesNotRead.isEmpty)
    #expect(result.notifications.isEmpty, "the first read is the Baseline")
    return harness
}

/// Real Lever and Ashby responses recorded by the owner on 2026-11-08. After re-capturing,
/// update the pinned values.
@Suite("Recorded company boards")
struct CompanyBoardFixtureTests {
    @Test func leversDemoBoard() async throws {
        let harness = try await checked(
            "lever-leverdemo.json", at: leverURL("leverdemo"), adding: "https://jobs.lever.co/leverdemo")
        #expect(try await harness.watcher.matches().isEmpty, "its only developer role is in Irvine, CA")

        try await harness.watcher.setLocationFilter(anyRemote)

        let matches = try await harness.watcher.matches()
        #expect(matches.count == 1)
        let developer = try #require(matches.first)
        #expect(developer.posting.postingID == "82fbbecc-5535-466b-a84b-7957cf49e443")
        #expect(developer.posting.title == "Senior Software Developer, Platform")
        #expect(developer.posting.company == "Leverdemo")
        #expect(developer.posting.locations == ["Irvine, CA"])
        #expect(developer.posting.isRemote == true)
        #expect(developer.posting.url == URL(string: "https://jobs.lever.co/leverdemo/82fbbecc-5535-466b-a84b-7957cf49e443"))
    }

    @Test func spotifysLeverBoard() async throws {
        let harness = try await checked(
            "lever-spotify.json", at: leverURL("spotify"), adding: "https://jobs.lever.co/spotify")
        #expect(try await harness.watcher.matches().isEmpty, "its roles are in Stockholm, London and the US")

        try await harness.watcher.setLocationFilter(anyRemote)

        #expect(try await harness.watcher.matches().count == 14)
    }

    @Test func supabasesAshbyBoard() async throws {
        let harness = try await checked("ashby-supabase.json", at: ashbyURL("supabase"))

        let matches = try await harness.watcher.matches()
        #expect(matches.count == 27)
        let platform = try #require(matches.first { $0.posting.title == "AI Platform Engineer" })
        #expect(platform.posting.postingID == "3b5d54ca-741b-45ac-bd3f-31605a0d3541")
        #expect(platform.posting.url == URL(string: "https://jobs.ashbyhq.com/supabase/3b5d54ca-741b-45ac-bd3f-31605a0d3541"))
        #expect(platform.posting.locations == ["Remote, Global"])
        #expect(platform.posting.company == "Supabase")
        #expect(!matches.contains { $0.posting.title.hasPrefix("Support Engineer") })
    }

    @Test func zapiersAshbyBoard() async throws {
        let harness = try await checked("ashby-zapier.json", at: ashbyURL("zapier"))

        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.title) == [
            "Sr. Engineer, Database Reliability", "Sr. Engineer, Infrastructure Security",
        ])
        #expect(matches.first?.posting.locations == ["NAMER", "EMEA"])
        #expect(matches.first?.posting.isRemote == true)
        #expect(matches.first?.posting.url == URL(string: "https://jobs.ashbyhq.com/zapier/904eb3dd-2cc0-48af-bb54-8ade5f7db686"))
    }

    @Test func duckDuckGosCountryRestrictedRoles() async throws {
        let harness = try await checked(
            "ashby-duck-duck-go.json", at: ashbyURL("duck-duck-go"), adding: "https://jobs.ashbyhq.com/duck-duck-go")

        #expect(try await harness.watcher.matches().map(\.posting.title) == [
            "Senior Web Security Engineer, Browser Platform",
        ])

        try await harness.watcher.setLocationFilter(anyRemote)

        let remote = try await harness.watcher.matches()
        #expect(remote.count == 5)
        let backend = try #require(remote.first { $0.posting.title == "Senior Backend Engineer" })
        #expect(backend.posting.locations.first == "USA (Remote)")
        #expect(backend.posting.locations.contains("South Africa (Remote)"))
    }
}
