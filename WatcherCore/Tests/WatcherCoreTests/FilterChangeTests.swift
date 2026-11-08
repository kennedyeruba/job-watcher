import Foundation
import Testing
import WatcherCore

private let backend = GreenhouseResponse.Job(id: 101, title: "Backend Engineer", location: "Home based - EMEA")
private let frontend = GreenhouseResponse.Job(id: 102, title: "Frontend Engineer", location: "Home based - EMEA")
private let qaAnalyst = GreenhouseResponse.Job(id: 103, title: "QA Analyst", location: "Home based - EMEA")
private let dataAnalyst = GreenhouseResponse.Job(id: 104, title: "Data Analyst", location: "Home based - EMEA")
private let usPlatform = GreenhouseResponse.Job(id: 105, title: "Platform Engineer", location: "USA (Remote)")

private func adding(include keyword: String, to filter: RoleFilter) -> RoleFilter {
    RoleFilter(include: filter.include + [keyword], exclude: filter.exclude)
}

private func adding(exclude keyword: String, to filter: RoleFilter) -> RoleFilter {
    RoleFilter(include: filter.include, exclude: filter.exclude + [keyword])
}

/// Spec stories 30 and 43–44, and ticket 04's tests.
@Suite("Changing the filters")
struct FilterChangeTests {
    @Test func theDefaultRoleFilterIsTheSpecsLists() async throws {
        let harness = Harness(canonicalLists: [])

        let filter = try await harness.watcher.roleFilter()

        #expect(filter == .default)
        #expect(filter.include.contains("full stack"))
        #expect(filter.exclude.contains("head of"))
    }

    @Test func addingAnIncludeKeywordMakesStoredPostingsMatchAsReadWithoutNotifying() async throws {
        let harness = Harness(canonicalLists: [backend, qaAnalyst])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, qaAnalyst, dataAnalyst])
        let check = try await harness.watcher.checkNow()
        #expect(check.notifications.isEmpty, "Data Analyst isn't a Match yet")

        try await harness.watcher.setRoleFilter(adding(include: "analyst", to: .default))

        let matches = try await harness.watcher.matches()
        #expect(Set(matches.map(\.posting.postingID)) == ["101", "103", "104"])
        #expect(matches.allSatisfy { $0.isRead })
        #expect(try await harness.watcher.checkNow().notifications.isEmpty)
    }

    @Test func aNewPostingMatchingAnAddedKeywordNotifies() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        try await harness.watcher.setRoleFilter(adding(include: "analyst", to: .default))
        harness.canonicalLists([backend, dataAnalyst])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.map(\.posting.postingID) == ["104"])
        #expect(result.notifications.count == 1)
    }

    @Test func anExcludeKeywordRemovesMatchesAndRemovingItBringsThemBackAsTheyWere() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(by: 3600)
        harness.canonicalLists([backend, frontend])
        _ = try await harness.watcher.checkNow()

        try await harness.watcher.setRoleFilter(adding(exclude: "frontend", to: .default))
        #expect(try await harness.watcher.matches().map(\.posting.postingID) == ["101"])

        try await harness.watcher.setRoleFilter(.default)
        let matches = try await harness.watcher.matches()
        #expect(matches.map(\.posting.postingID) == ["102", "101"])
        #expect(matches.map(\.isRead) == [false, true])
    }

    @Test func changingTheLocationFilterReevaluatesStoredPostingsWithoutNotifying() async throws {
        let harness = Harness(canonicalLists: [backend])
        _ = try await harness.watcher.checkNow()
        harness.canonicalLists([backend, usPlatform])
        let check = try await harness.watcher.checkNow()
        #expect(check.notifications.isEmpty, "a US-only role isn't open to the Home Region")

        try await harness.watcher.setLocationFilter(
            LocationFilter(option: .anyRemote, homeRegion: .default, countsNoStatedLocation: true))

        let matches = try await harness.watcher.matches()
        #expect(Set(matches.map(\.posting.postingID)) == ["101", "105"])
        #expect(matches.allSatisfy { $0.isRead })
        #expect(try await harness.watcher.checkNow().notifications.isEmpty)
    }

    @Test func keywordsAreTidied() async throws {
        let harness = Harness(canonicalLists: [])

        try await harness.watcher.setRoleFilter(
            RoleFilter(include: ["  Analyst ", "", "analyst", "--", "engineer"], exclude: ["Intern", "intern"]))

        let filter = try await harness.watcher.roleFilter()
        #expect(filter.include == ["Analyst", "engineer"])
        #expect(filter.exclude == ["Intern"])
    }

    @Test func savingTheDefaultsKeepsThemIntact() async throws {
        let harness = Harness(canonicalLists: [])

        try await harness.watcher.setRoleFilter(.default)

        #expect(try await harness.watcher.roleFilter() == .default)
    }

    @Test func theRoleFilterSurvivesARelaunch() async throws {
        let harness = Harness(canonicalLists: [])
        let custom = RoleFilter(include: ["analyst"], exclude: ["intern"])

        try await harness.watcher.setRoleFilter(custom)

        #expect(try await harness.relaunched().roleFilter() == custom)
    }
}
