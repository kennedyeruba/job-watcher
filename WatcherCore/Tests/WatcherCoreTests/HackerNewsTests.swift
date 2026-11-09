import Foundation
import Testing
import WatcherCore

private let anywhere = LocationFilter(option: .anywhere, homeRegion: .default, countsNoStatedLocation: true)
private let anyRemote = LocationFilter(option: .anyRemote, homeRegion: .default, countsNoStatedLocation: true)
private let noStatedLocationOff = LocationFilter(option: .openToMyRegion, homeRegion: .default, countsNoStatedLocation: false)

private let october = (story: 49_922_569, title: "Ask HN: Who is hiring? (October 2026)")
private let november = (story: 50_000_002, title: "Ask HN: Who is hiring? (November 2026)")

/// Answers whoishiring's submissions with `stories` (newest first), each listing its comments.
private func serve(_ harness: Harness, stories: [(id: Int, title: String, comments: [(id: Int, html: String)])]) {
    harness.transport.answer(hackerNewsUserURL, with: HackerNewsResponse.user(submitted: stories.map(\.id)))
    for story in stories {
        harness.transport.answer(
            hackerNewsItemURL(story.id),
            with: HackerNewsResponse.story(id: story.id, title: story.title, comments: story.comments.map(\.id)))
        for comment in story.comments {
            harness.transport.answer(
                hackerNewsItemURL(comment.id), with: HackerNewsResponse.comment(id: comment.id, parent: story.id, html: comment.html))
        }
    }
}

/// The Matches from Hacker News.
private func hackerNewsMatches(in harness: Harness) async throws -> [Match] {
    let source = try #require(try await harness.watcher.sources().first { $0.source.kind == .hackerNews })
    return try await harness.watcher.matches().filter { $0.posting.sourceID == source.id }
}

/// The Posting a thread with one comment whose HTML is `html` gives, under the Anywhere filter.
private func posting(fromComment html: String) async throws -> Posting {
    let harness = Harness(canonicalLists: [])
    serve(harness, stories: [(november.story, november.title, [(1, html)])])
    try await harness.watcher.setLocationFilter(anywhere)
    try await harness.watcher.setRoleFilter(RoleFilter(include: ["engineer", "developer", "roles"], exclude: []))
    _ = try await harness.watcher.checkNow()
    return try #require(try await hackerNewsMatches(in: harness).first).posting
}

/// Real responses recorded by the owner on 2026-11-09, and ticket 07's tests.
@Suite("Hacker News “Who is hiring”")
struct HackerNewsTests {
    // MARK: Recorded thread

    /// Serves the recorded "Ask HN: Who is hiring? (November 2026)" thread: 253 top-level
    /// comments, 22 deleted and 19 dead, leaving 212 Postings.
    private func recordedThread() throws -> Harness {
        let harness = Harness(canonicalLists: [])
        let recorded = try #require(
            try JSONSerialization.jsonObject(with: try fixture("hn-whoishiring.json")) as? [String: Any])
        let user = try #require(recorded["user"])
        let items = try #require(recorded["items"] as? [String: Any])
        harness.transport.answer(hackerNewsUserURL, with: .ok(try JSONSerialization.data(withJSONObject: user)))
        for (id, item) in items {
            let body = try JSONSerialization.data(withJSONObject: item, options: .fragmentsAllowed)
            harness.transport.answer(hackerNewsItemURL(try #require(Int(id))), with: .ok(body))
        }
        return harness
    }

    @Test func theRecordedThreadGivesOnePostingPerLiveTopLevelComment() async throws {
        let harness = try recordedThread()

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.isEmpty)
        #expect(result.notifications.isEmpty, "the first read is the Baseline")
        // 107 of the 210 Postings (212 live comments less 2 job seekers) pass the Role Filter;
        // 14 are open to Ghana or state no location.
        let matches = try await hackerNewsMatches(in: harness)
        #expect(matches.count == 14)
        #expect(!matches.contains { $0.posting.postingID == "50382899" }, "a job seeker: \"I'm Rajneesh Verma, …\"")
        let devOps = try #require(matches.first { $0.posting.postingID == "50338732" })
        #expect(devOps.posting.company == "Simple Analytics")
        #expect(devOps.posting.title == "DevOps Engineer")
        #expect(devOps.posting.locations == ["REMOTE (worldwide, any timezone)"])
        #expect(devOps.posting.isRemote == true)
        #expect(devOps.posting.url == URL(string: "https://news.ycombinator.com/item?id=50338732"))
        #expect(devOps.posting.fullText?.hasPrefix(
            "Simple Analytics | DevOps Engineer | REMOTE (worldwide, any timezone) | Full-time") == true)
        #expect(devOps.posting.fullText?.contains("\n\nHi HN, I'm Adriaan.") == true)
        #expect(!matches.contains { $0.posting.postingID == "50420399" }, "OpenTrain AI: REMOTE (US)")

        try await harness.watcher.setLocationFilter(noStatedLocationOff)
        #expect(try await hackerNewsMatches(in: harness).count == 7)

        try await harness.watcher.setLocationFilter(anyRemote)
        #expect(try await hackerNewsMatches(in: harness).count == 62)

        try await harness.watcher.setLocationFilter(anywhere)
        let all = try await hackerNewsMatches(in: harness)
        #expect(all.count == 107)
        let jpMorgan = try #require(all.first { $0.posting.postingID == "50340287" })
        #expect(jpMorgan.posting.company == "JPMorganChase")
        #expect(jpMorgan.posting.title == "Lead Software Engineer")
        #expect(jpMorgan.posting.locations == ["ONSITE (Jersey City, NJ)"])
        #expect(jpMorgan.posting.isRemote == false)
        let duranta = try #require(all.first { $0.posting.postingID == "50340942" })
        #expect(duranta.posting.company == "Duranta")
        #expect(duranta.posting.title.hasPrefix("Computer vision engineer, enterprise account representative"))
        let seal = try #require(all.first { $0.posting.postingID == "50424162" })
        #expect(seal.posting.company == "Seal (YC S20)")
        #expect(seal.posting.location == "London | ONSITE")
    }

    // MARK: First lines

    @Test("First lines in the common formats", arguments: [
        ("Acme | Senior Backend Engineer | Accra, Ghana | REMOTE | Full-time | $120k",
         "Acme", "Senior Backend Engineer", ["Accra, Ghana", "REMOTE"]),
        ("Acme (https://acme.com) | London, UK | ONSITE | Software Engineer",
         "Acme", "Software Engineer", ["London, UK", "ONSITE"]),
        ("Acme | Frontend Developer (Remote, US only) | Full-time",
         "Acme", "Frontend Developer (Remote, US only)", ["Remote, US only"]),
        ("Acme | Jersey City, NJ | Platform Engineer", "Acme", "Platform Engineer", ["Jersey City, NJ"]),
        ("Acme | Software Engineer | Python, React, AI Agents | Remote (EU)",
         "Acme", "Software Engineer | Python, React, AI Agents", ["Remote (EU)"]),
        ("Software Engineer — Remote — US Only", "", "Software Engineer — Remote — US Only", ["Remote", "US Only"]),
        ("Acme | Multiple roles | Remote", "Acme", "Multiple roles", ["Remote"]),
        ("Duranta (https://getduranta.com/) is hiring a computer vision engineer, and sales representatives.",
         "Duranta", "Computer vision engineer, and sales representatives.", []),
        ("Rapiscan Systems and its parent company OSI are hiring for a service engineer.",
         "Rapiscan Systems and its parent company OSI", "Service engineer.", []),
        ("We are hiring an engineer at Acme.", "", "We are hiring an engineer at Acme.", []),
    ])
    func firstLine(line: String, company: String, title: String, locations: [String]) async throws {
        let posting = try await posting(fromComment: line + "<p>We build things.")

        #expect(posting.company == company)
        #expect(posting.title == title)
        #expect(posting.locations == locations)
    }

    @Test func aFirstLinesHTMLIsDecodedAndItsLinksDropped() async throws {
        let posting = try await posting(fromComment: #"""
        Acme &amp; Co | Back&#x2F;Front-end Engineer | <a href="https:&#x2F;&#x2F;acme.com" rel="nofollow">https:&#x2F;&#x2F;acme.com</a> | REMOTE (Worldwide)<p>We&#x27;re &quot;small&quot;.<p>Apply: <a href="https:&#x2F;&#x2F;acme.com&#x2F;jobs">https:&#x2F;&#x2F;acme.com&#x2F;jobs</a>
        """#)

        #expect(posting.company == "Acme & Co")
        #expect(posting.title == "Back/Front-end Engineer")
        #expect(posting.locations == ["REMOTE (Worldwide)"])
        #expect(posting.isRemote == true)
        #expect(posting.fullText == """
        Acme & Co | Back/Front-end Engineer | https://acme.com | REMOTE (Worldwide)

        We're "small".

        Apply: https://acme.com/jobs
        """)
    }

    @Test func theFiltersApplyToTheFirstLineOnly() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [(november.story, november.title, [
            (1, "Acme | Product Designer | REMOTE (Worldwide)<p>We also hire software engineers."),
            (2, "Acme | Backend Engineer | REMOTE<p>You must live in the US."),
            (3, "Acme | Frontend Engineer | REMOTE (US)<p>Open to candidates worldwide."),
        ])])

        _ = try await harness.watcher.checkNow()

        #expect(try await hackerNewsMatches(in: harness).map { $0.posting.postingID } == ["2"])
    }

    // MARK: Following the thread

    @Test func aNewMonthsThreadIsFollowedAndItsCommentsAreNewPostings() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [(october.story, october.title, [
            (11, "Acme | Backend Engineer | REMOTE (Worldwide)"),
        ])])
        _ = try await harness.watcher.checkNow()
        harness.clock.advance(days: 30)
        serve(harness, stories: [
            (november.story, november.title, [
                (21, "Globex | Frontend Engineer | REMOTE (Worldwide)"),
                (22, "Initech | Mobile Developer | Accra, Ghana"),
            ]),
            (50_000_001, "Ask HN: Who wants to be hired? (November 2026)", []),
            (october.story, october.title, [(11, "Acme | Backend Engineer | REMOTE (Worldwide)")]),
        ])

        let result = try await harness.watcher.checkNow()

        #expect(result.newMatches.map { $0.posting.postingID } == ["21", "22"])
        #expect(result.notifications.count == 1)
        let matches = try await hackerNewsMatches(in: harness)
        #expect(matches.map { $0.posting.postingID } == ["21", "22", "11"])
        #expect(matches.map(\.isClosed) == [false, false, true], "the old thread's Postings close")
    }

    @Test func theNewestHiringStoryIsFoundAmongTheAccountsOtherStories() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [
            (50_000_003, "Ask HN: Freelancer? Seeking freelancer? (November 2026)", []),
            (50_000_001, "Ask HN: Who wants to be hired? (November 2026)", []),
            (november.story, november.title, [(21, "Globex | Frontend Engineer | REMOTE (Worldwide)")]),
        ])

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.isEmpty)
        #expect(try await hackerNewsMatches(in: harness).map { $0.posting.postingID } == ["21"])
    }

    @Test func commentsAlreadyRememberedAreNotReadAgain() async throws {
        let harness = Harness(canonicalLists: [])
        let first: [(id: Int, html: String)] = [(21, "Globex | Frontend Engineer | REMOTE (Worldwide)")]
        serve(harness, stories: [(november.story, november.title, first)])
        _ = try await harness.watcher.checkNow()
        serve(harness, stories: [(november.story, november.title, first + [(22, "Initech | Backend Engineer | Remote")])])
        let sentBefore = harness.transport.sent.count

        let result = try await harness.watcher.checkNow()

        let sent = harness.transport.sent.dropFirst(sentBefore).map(\.url)
        #expect(sent.contains(hackerNewsItemURL(22)))
        #expect(!sent.contains(hackerNewsItemURL(21)))
        #expect(result.newMatches.map { $0.posting.postingID } == ["22"])
        #expect(try await hackerNewsMatches(in: harness).count == 2)
    }

    @Test func jobSeekersCommentsAreNotPostings() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [(november.story, november.title, [
            (21, "I'm Ama Mensah, a backend engineer in Accra looking for remote work."),
            (22, "I am a frontend developer open to offers | Remote"),
            (23, "I&#x27;m hiring a backend engineer at Acme, remote worldwide.<p>Write to me."),
            (24, "Globex | Frontend Engineer | REMOTE (Worldwide)"),
        ])])

        _ = try await harness.watcher.checkNow()

        #expect(try await hackerNewsMatches(in: harness).map { $0.posting.postingID } == ["23", "24"])
    }

    @Test func aJobSeekerRememberedEarlierIsNoLongerListed() async throws {
        let harness = Harness(canonicalLists: [])
        let seeker = "I'm Ama Mensah, a backend engineer in Accra."
        serve(harness, stories: [(november.story, november.title, [(21, seeker)])])
        let hackerNews = try #require(try await harness.watcher.sources().first { $0.source.kind == .hackerNews })
        var state = try await harness.store.load()
        state.baselinedSources.insert(hackerNews.id)
        state.postings.append(PostingRecord(
            posting: Posting(
                sourceID: hackerNews.id, postingID: "21", title: seeker, company: "", location: "", locations: [],
                url: URL(string: "https://news.ycombinator.com/item?id=21")!, fullText: seeker),
            firstSeen: harness.clock.now(), closedAt: nil, isRead: true))
        try await harness.store.save(state)

        _ = try await harness.watcher.checkNow()

        #expect(try await hackerNewsMatches(in: harness).map(\.isClosed) == [true])
    }

    @Test func deletedAndDeadCommentsAreNotPostings() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [(november.story, november.title, [
            (21, "Globex | Frontend Engineer | REMOTE (Worldwide)"),
            (22, "Initech | Backend Engineer | REMOTE (Worldwide)"),
        ])])
        harness.transport.answer(hackerNewsItemURL(22), with: HackerNewsResponse.deletedComment(id: 22, parent: november.story))
        harness.transport.answer(hackerNewsItemURL(23), with: .ok(Data(
            #"{"by": "x", "dead": true, "id": 23, "parent": 50000002, "text": "Spam | Engineer | Remote", "type": "comment"}"#.utf8)))
        harness.transport.answer(
            hackerNewsItemURL(november.story),
            with: HackerNewsResponse.story(id: november.story, title: november.title, comments: [21, 22, 23]))

        _ = try await harness.watcher.checkNow()

        #expect(try await hackerNewsMatches(in: harness).map { $0.posting.postingID } == ["21"])
    }

    @Test func noHiringStoryMeansTheSourceIsNotRead() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [(november.story, november.title, [(21, "Globex | Frontend Engineer | REMOTE (Worldwide)")])])
        _ = try await harness.watcher.checkNow()
        serve(harness, stories: [(50_000_001, "Ask HN: Who wants to be hired? (November 2026)", [])])

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.map { $0.source.kind } == [.hackerNews])
        #expect(result.sourcesNotRead.first?.reason == .unreadable)
        #expect(try await hackerNewsMatches(in: harness).map(\.isClosed) == [false])
    }

    @Test func aCommentThatCantBeReadFailsTheRead() async throws {
        let harness = Harness(canonicalLists: [])
        serve(harness, stories: [(november.story, november.title, [(21, "Globex | Frontend Engineer | REMOTE (Worldwide)")])])
        harness.transport.answer(hackerNewsItemURL(21), with: .response(status: 500, body: Data()))

        let result = try await harness.watcher.checkNow()

        #expect(result.sourcesNotRead.first?.reason == .status(500))
    }

    // MARK: Seeding and adding back

    @Test func aStoreFromTicket06GetsHackerNews() async throws {
        let earlier = Harness(canonicalLists: [])
        _ = try await earlier.watcher.sources()
        var old = try await earlier.store.load()
        let hackerNews = try #require(old.sources.first { $0.source.kind == .hackerNews })
        old.sources.removeAll { $0.id == hackerNews.id }
        old.seededSources.remove(hackerNews.id)
        let store = FakeStore()
        try await store.save(old)

        let harness = Harness(canonical: .ok(GreenhouseResponse.body([])), store: store)

        #expect(try await harness.watcher.sources().last?.source.kind == .hackerNews)
        #expect(try await harness.watcher.sources().count == seededSourceCount)
    }

    @Test func aHackerNewsLinkIsRecognised() async throws {
        let harness = Harness(canonicalLists: [])
        let existing = try #require(try await harness.watcher.sources().first { $0.source.kind == .hackerNews })

        await #expect(throws: AddSourceError.alreadyAdded(existing.source)) {
            try await harness.watcher.addSource(fromLink: "https://news.ycombinator.com/item?id=50338728")
        }
    }
}
