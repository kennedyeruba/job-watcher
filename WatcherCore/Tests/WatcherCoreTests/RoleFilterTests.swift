import Testing

/// The default Role Filter (spec stories 31–33), driven through Check Now.
@Suite("Default Role Filter")
struct RoleFilterTests {
    @Test("Titles with a default include term match", arguments: [
        "Engineer", "Senior Software Engineer", "Web Developer", "Programmer",
        "Frontend Engineer", "Front-End Engineer", "Front End Developer",
        "Backend Engineer", "Back-end Developer",
        "Full Stack Developer", "Full-Stack Engineer",
        "Mobile Lead", "iOS Specialist", "Android Lead", "DevOps Specialist", "SRE",
        "Platform Lead", "Infrastructure Specialist", "Data Engineer", "ML Engineer",
        "Sr. Engineer, Database Reliability",
    ])
    func includedTitleMatches(title: String) async throws {
        #expect(try await matchedTitles([title]) == [title])
    }

    @Test("Matching ignores case", arguments: ["SOFTWARE ENGINEER", "software engineer", "IOS DEVELOPER", "devops lead"])
    func matchingIgnoresCase(title: String) async throws {
        #expect(try await matchedTitles([title]) == [title])
    }

    @Test("Include terms match whole words only", arguments: [
        "Webflow Marketing Lead",
        "Engineering Coordinator",
        "Platforms Partnerships Lead",
        "Mobiles Category Buyer",
        "Developmental Editor",
        "Account Executive",
    ])
    func partialWordDoesNotMatch(title: String) async throws {
        #expect(try await matchedTitles([title]).isEmpty)
    }

    @Test("Titles with a default exclude term are dropped", arguments: [
        "Sales Engineer", "Solutions Engineer", "Support Engineer",
        "Technical Recruiter, Software", "Talent Partner, Web",
        "Engineering Manager, Web", "Director of Software Engineering",
        "VP, Software", "Head of Platform",
        "SALES ENGINEER, EMEA",
    ])
    func excludedTitleIsDropped(title: String) async throws {
        #expect(try await matchedTitles([title]).isEmpty)
    }

    @Test("Exclude terms match whole words only")
    func excludeTermsMatchWholeWords() async throws {
        // "Salesforce" is not "sales"; "Talented" is not "talent"; "Heads" is not "head".
        let titles = ["Salesforce Engineer", "Talented Developer", "Heads-up Display Engineer"]
        #expect(try await matchedTitles(titles) == titles)
    }
}
