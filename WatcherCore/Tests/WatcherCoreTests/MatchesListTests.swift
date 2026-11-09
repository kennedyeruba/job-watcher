import Foundation
import Testing
import WatcherCore

private let backend = GreenhouseResponse.Job(id: 101, title: "Backend Engineer", location: "EMEA")
private let frontend = GreenhouseResponse.Job(id: 102, title: "Frontend Engineer", location: "Worldwide")
private let mobile = GreenhouseResponse.Job(id: 103, title: "Mobile Developer", location: "Africa")

private func supabaseBoard(_ ids: [String]) -> Reply {
    let jobs = ids.map { id in
        #"{"id": "\#(id)", "title": "Platform Engineer \#(id)", "jobUrl": "https://jobs.ashbyhq.com/supabase/\#(id)", "location": "Remote, Global", "isListed": true}"#
    }
    return .ok(Data(#"{"apiVersion": "1", "jobs": [\#(jobs.joined(separator: ","))]}"#.utf8))
}

/// A harness whose first Check recorded `backend` as Canonical's Baseline, and whose second
/// found `frontend` and `mobile` as new Matches, both Unread.
private func harnessWithTwoNewMatches() async throws -> Harness {
    let harness = Harness(canonicalLists: [backend])
    _ = try await harness.watcher.checkNow()
    harness.clock.advance(by: 3600)
    harness.canonicalLists([backend, frontend, mobile])
    _ = try await harness.watcher.checkNow()
    return harness
}

private func id(_ match: Match?) throws -> PostingIdentity {
    try #require(match).id
}

/// Spec stories 53–58 and ticket 10.
@Suite("The Matches list")
struct MatchesListTests {
    @Test func theUnreadCountIsTheNewMatches() async throws {
        let harness = try await harnessWithTwoNewMatches()

        #expect(try await harness.watcher.unreadCount() == 2)
        let matches = try await harness.watcher.matches()
        #expect(matches.map { $0.posting.postingID } == ["102", "103", "101"], "newest first")
        #expect(matches.map { $0.isRead } == [false, false, true], "the Baseline is Read")
    }

    @Test func openingOrMarkingAMatchReadLowersTheCount() async throws {
        let harness = try await harnessWithTwoNewMatches()
        let frontendMatch = try await harness.watcher.matches().first { $0.posting.postingID == "102" }

        try await harness.watcher.markRead([try id(frontendMatch)])

        #expect(try await harness.watcher.unreadCount() == 1)
        #expect(try await harness.relaunched().matches().first { $0.posting.postingID == "102" }?.isRead == true)
    }

    @Test func aMatchCanBeMarkedUnreadAgain() async throws {
        let harness = try await harnessWithTwoNewMatches()
        let backendMatch = try await harness.watcher.matches().first { $0.posting.postingID == "101" }

        try await harness.watcher.markUnread([try id(backendMatch)])

        #expect(try await harness.watcher.unreadCount() == 3)
    }

    @Test func markAllReadZeroesTheCount() async throws {
        let harness = try await harnessWithTwoNewMatches()

        try await harness.watcher.markAllRead()

        #expect(try await harness.watcher.unreadCount() == 0)
        #expect(try await harness.watcher.matches().allSatisfy { $0.isRead })
    }

    @Test func aHiddenMatchLeavesTheListAndTheCountForGood() async throws {
        let harness = try await harnessWithTwoNewMatches()
        let mobileMatch = try await harness.watcher.matches().first { $0.posting.postingID == "103" }

        try await harness.watcher.hide(try id(mobileMatch))

        #expect(try await harness.watcher.matches().map { $0.posting.postingID } == ["102", "101"])
        #expect(try await harness.watcher.unreadCount() == 1)
        #expect(try await harness.watcher.sourceCounts().first?.matches == 2)
        #expect(try await harness.watcher.sourceCounts().first?.openPostings == 3, "a Hidden Match is still a Posting")

        harness.clock.advance(by: 3600)
        _ = try await harness.watcher.checkNow()
        #expect(try await harness.relaunched().matches().map { $0.posting.postingID } == ["102", "101"],
                "it stays hidden when its Source lists it again")
    }

    @Test func aHiddenMatchIsntCountedByMarkAllRead() async throws {
        let harness = try await harnessWithTwoNewMatches()
        let mobileMatch = try await harness.watcher.matches().first { $0.posting.postingID == "103" }
        try await harness.watcher.hide(try id(mobileMatch))
        try await harness.watcher.markAllRead()

        try await harness.watcher.setRoleFilter(.default)

        #expect(try await harness.watcher.unreadCount() == 0)
    }

    @Test func theListCanBeFilteredBySource() async throws {
        let harness = Harness(canonicalLists: [backend])
        harness.transport.answer(ashbyURL("supabase"), with: supabaseBoard(["s1"]))
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(by: 3600)
        harness.canonicalLists([backend, frontend])
        harness.transport.answer(ashbyURL("supabase"), with: supabaseBoard(["s1", "s2"]))
        _ = try await harness.watcher.checkNow()
        let sources = try await harness.watcher.sources()
        let canonical = try #require(sources.first { $0.source.name == "Canonical" })
        let supabase = try #require(sources.first { $0.source.name == "Supabase" })

        #expect(try await harness.watcher.matches(of: canonical.id).map { $0.posting.postingID } == ["102", "101"])
        #expect(try await harness.watcher.matches(of: supabase.id).map { $0.posting.postingID } == ["s2", "s1"])
        #expect(try await harness.watcher.matches().count == 4)

        try await harness.watcher.markAllRead(of: canonical.id)

        #expect(try await harness.watcher.unreadCount() == 1, "Supabase's new Match is still Unread")
        #expect(try await harness.watcher.matches(of: supabase.id).first?.isRead == false)
    }
}
