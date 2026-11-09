# job-watcher v1

**Status:** ready-for-agent

## Problem Statement

I'm a software developer in Accra looking for remote-friendly engineering roles. The good roles are spread across several remote-jobs boards, the monthly Hacker News "Who is hiring" thread, and the careers boards of individual companies. Checking them all by hand every day is tedious and easy to skip. Most "remote" roles turn out to be restricted to the US or to specific countries, so I waste time opening roles I can't take. When I do skip a day, I don't know what I missed.

## Solution

job-watcher is a small native menu-bar app on my Mac. It reads a set of Sources once a day, at a time I choose, or when I press Check Now. It works out which Postings are new since it last looked. It keeps only the Matches: Postings whose title is a software engineering or developer role and whose location is open to someone in Ghana. It tells me about them with a single macOS notification. The menu-bar icon shows how many Matches are Unread, and its list lets me open, read or hide each one. It ships with a recommended set of remote-jobs feeds and company boards. I can add another company board by pasting its link. It never scrapes arbitrary pages, it respects how often each Source allows being read, and it runs entirely on my Mac.

## User Stories

### Sources

1. As the owner, I want job-watcher to start with We Work Remotely, Remote OK, Remotive, Himalayas, Jobicy and Hacker News "Who is hiring" already added, so that it is useful from the first run.
2. As the owner, I want job-watcher to start with the company boards of Canonical, Supabase, Zapier, Oyster, PostHog, Automattic, Wikimedia and Sourcegraph already added, so that I'm watching companies known to hire into my region.
3. As the owner, I want to add a company board by pasting its Greenhouse, Lever or Ashby link, so that I don't need to know its board token or Source kind.
4. As the owner, I want a pasted link that isn't a supported Source kind to be refused with a clear message naming the supported kinds, so that I understand why it didn't work.
5. As the owner, I want adding a Source that already exists to be refused, so that I don't get duplicate Matches from the same board.
6. As the owner, I want to remove a Source, so that I can stop watching a company I'm no longer interested in.
7. As the owner, I want to turn a Source off without removing it, so that I can pause it and keep its history.
8. As the owner, I want each Source in the list to show its name, its Source kind, when it was last checked successfully, and its Fetch Allowance where one applies, so that I know what is being watched and how fresh it is.
9. As the owner, I want a Source that has failed 2 Checks in a row to be marked as a Failing Source, so that a board that silently stops working doesn't go unnoticed.
10. As the owner, I want one notification when a Source becomes a Failing Source, and no repeats while it stays failing, so that I'm told once without being nagged.
11. As the owner, I want a Failing Source to return to normal as soon as a Check reads it successfully, so that the badge reflects reality.
12. As the owner, I want Hacker News "Who is hiring" to follow the current month's thread automatically, so that I never have to update a link each month.

### Checking

13. As the owner, I want a Daily Check at a time I choose, 8:00 by default, so that Matches arrive at a predictable time.
14. As the owner, I want a missed Daily Check (Mac asleep or off) to run as soon as the Mac next wakes or job-watcher next starts, so that I never miss a day.
15. As the owner, I want at most one Daily Check per day, even if the Mac wakes several times, so that Sources aren't read more than needed.
16. As the owner, I want a Check Now button, so that I can look for new roles whenever I like.
17. As the owner, I want Check Now to run straight away when no Source would be read sooner than its Fetch Allowance permits, so that I'm not asked to confirm needlessly.
18. As the owner, I want Check Now to warn me when some Sources would be read sooner than their Fetch Allowance permits, naming those Sources, so that I can stay within each board's terms.
19. As the owner, I want that warning to offer "Skip them" (the default) and "Check anyway", so that I decide, and the safe choice is the easy one.
20. As the owner, I want a Check to carry on when one Source fails, so that a single broken board doesn't block the others.
21. As the owner, I want to see that a Check is running and when the last one finished, so that I know the app is alive.
22. As the owner, I want Sources whose Postings appear late (such as Remotive's 24-hour delay) to be accepted as they are, so that I still get those Matches even if they're not instant.

### New Postings and Baselines

23. As the owner, I want the Postings already on a Source when I add it to become its Baseline, with no notification, so that adding a board doesn't flood me.
24. As the owner, I want Baseline Matches still to appear in my list as Read, so that I can browse what's already open.
25. As the owner, I want a Posting to count as new the first time job-watcher sees its ID on that Source, regardless of the date it claims, so that late-published and back-dated roles aren't missed.
26. As the owner, I want a role reposted under a new ID to count as a New Posting, so that reposts reach me.
27. As the owner, I want a Posting that disappears from its Source to become a Closed Posting and stay in my list marked closed, so that I understand why its link may no longer work.
28. As the owner, I want Closed Postings to be cleared out 30 days after they close, so that the list doesn't grow forever.
29. As the owner, I want a Closed Posting that reappears with the same ID to become open again without a new notification, so that a board's glitch doesn't trigger a notification.

### Matching

30. As the owner, I want a Role Filter with editable include and exclude keyword lists applied to Posting titles, so that only software engineering and developer roles become Matches.
31. As the owner, I want the default include list to be engineer, developer, software, programmer, frontend/front-end, backend/back-end, full stack/full-stack, mobile, iOS, Android, web, DevOps, SRE, platform, infrastructure, data engineer and ML engineer, so that common engineering titles match out of the box.
32. As the owner, I want the default exclude list to be sales engineer, solutions engineer, support engineer, recruiter, talent, manager, director, VP and head of, so that non-coding roles with "engineer" in the title are dropped.
33. As the owner, I want keyword matching to ignore case and match whole words, so that "Web Developer" matches "web" but "Webflow Marketing Lead" doesn't.
34. As the owner, I want a Location Filter with three options, each with a one-line explanation shown under it in settings, so that I understand what each choice does:
    - **Open to my region:** worldwide roles, roles open to a region that contains my Home Region (such as EMEA or Africa), or roles in my country or city. This is the default.
    - **Any remote:** any role marked remote, wherever it is restricted to.
    - **Anywhere:** no location filtering.
35. As the owner, I want my Home Region (country, city and containing regions, Ghana / Accra / Africa / EMEA by default) to be a setting, so that the filter still works if I move.
36. As the owner, under "Open to my region", I want "Worldwide", "Anywhere", "Global" and similar to count, so that truly global roles match.
37. As the owner, under "Open to my region", I want a location naming a different country to be rejected, including "South Africa (Remote)", "Remote, Germany" and "USA (Remote)", so that country-restricted roles don't pass just because of a shared word.
38. As the owner, I want a Posting with several locations to match if any one of them qualifies, so that a role open to EMEA and the US still reaches me.
39. As the owner, I want a "Count roles with no stated location" toggle, on by default, so that I choose whether ambiguous roles reach me.
40. As the owner, I want a Posting listed only as plain "Remote" to count as No Stated Location, so that it follows that toggle.
41. As the owner, I want the structured location fields that some Sources provide (Himalayas location restrictions, Remotive candidate location, Jobicy geo, Ashby remote flag and secondary locations, Lever all-locations) to be used where present, so that matching is as accurate as each Source allows.
42. As the owner, I want the Role Filter and Location Filter applied to the first line of each Hacker News "Who is hiring" comment, so that those free-text Postings can be matched.
43. As the owner, I want editing either filter to re-apply it to the Postings job-watcher already has, so that my list always reflects my current filters.
44. As the owner, I want Postings that start matching after a filter change to appear as Read with no notification, so that changing a setting doesn't flood me.
45. As the owner, I want the same role on two Sources to appear as two Matches, each linking to its own Source, so that nothing is merged wrongly.

### Notifications

46. As the owner, I want a Check that finds exactly one new Match to send one notification showing its title, company and location, so that I can judge it at a glance.
47. As the owner, I want clicking that notification to open the Posting on its Source in my browser, so that I can apply straight away and the Source gets its link-back.
48. As the owner, I want a Check that finds several new Matches to send a single summary notification ("7 new roles · 3 Sources"), so that I'm not buried in notifications.
49. As the owner, I want clicking the summary notification to open job-watcher's list, so that I can review them together.
50. As the owner, I want a Check that finds no new Matches to send no notification, so that silence means nothing new.
51. As the owner, on first run, I want job-watcher to ask for notification permission, and to show a clear in-app note if I decline, so that I know why I'm not getting notifications.

### The list and menu bar

52. As the owner, I want job-watcher to live in the menu bar with no Dock icon, so that it stays out of the way.
53. As the owner, I want the menu-bar icon to show the number of Unread Matches, so that I know at a glance whether there's something to look at.
54. As the owner, I want a list of Matches, newest first, showing title, company, location, Source and when it was first seen, so that I can scan them quickly.
55. As the owner, I want to filter the list by Source, so that I can focus on one board.
56. As the owner, I want opening a Match to mark it Read, so that the Unread count goes down naturally.
57. As the owner, I want to mark Matches Read or Unread by hand, and mark all Read, so that I can manage the list quickly.
58. As the owner, I want to hide a Match, so that roles I've ruled out stop cluttering the list.
59. As the owner, I want to see the full text of a Hacker News Posting inside the app, so that I can read it without opening the thread.

### Settings and lifecycle

60. As the owner, I want job-watcher to launch at login by default, with macOS asking me to approve it, so that it keeps working after a restart.
61. As the owner, I want to switch launch at login off in settings, so that I stay in control.
62. As the owner, I want my Sources, Postings, Read/Hidden state and settings kept across restarts, so that nothing is lost when the app quits.
63. As the owner, I want job-watcher to use very little battery and memory while idle, so that I forget it's running.

## Implementation Decisions

- **Platform:** a native Swift/SwiftUI menu-bar app (`MenuBarExtra`, `LSUIElement`) targeting macOS 26. It's built locally with Xcode 27.2 and Swift 6.4.2, and the automatic ad-hoc signature is enough to run it. See ADR 0001.
- **Two parts.** A Swift package, **Watcher core**, holds all decision-making logic and has no dependency on SwiftUI or AppKit. A thin **app shell** owns the menu-bar UI, notification delivery, scheduling, launch at login and the real network transport. The shell only displays or sends what Watcher core returns.
- **Watcher core's interface** is the single test seam, a small set of operations:
  - add a Source from a pasted link, remove it, or turn it on or off
  - run a Check (Daily or Check Now, with "skip" or "check anyway" for Sources whose Fetch Allowance would be exceeded)
  - preview a Check Now, which returns the Sources that would exceed their Fetch Allowance
  - set the Role Filter, Location Filter, Home Region and "no stated location" toggle
  - mark a Match Read, Unread or Hidden, or mark all Read
  - query Matches (optionally by Source), Sources with their health, and the Unread count

  A Check returns a plain-data result: the new Matches, the notifications to send (one single, one summary, or none, plus any Failing Source notifications), and the updated Source health.
- **Injected dependencies,** each with a fake for tests:
  - an HTTP transport, which takes a request and returns status and body
  - a clock
  - a store
- **Source kinds** (see ADR 0002). Each one maps a raw response to Postings with a stable ID, title, company, location text plus any structured location fields, the Posting's URL, and optional full text:
  - **Greenhouse** company board: the public job board API, keyed by `id`.
  - **Lever** company board: the public postings API, keyed by `id`.
  - **Ashby** company board: the public job board API, keyed by the job's `id`. The API doesn't document it, but returns a stable one (checked 2026-11-08); the Posting's URL is the fallback key, since it changes if the company renames its board.
  - **We Work Remotely:** the programming RSS feeds (full-stack, back-end, front-end, programming, and DevOps and sysadmin), keyed by RSS guid or link. A job in several feeds is one Posting. Its `country` list, when given, narrows its `region`.
  - **Remote OK:** the JSON feed with a development tag. It must link back to Remote OK.
  - **Remotive:** the API's software-development category, keyed by `id`. On 2026-11-08 the public API returned only 13 jobs from mixed categories, whatever the category asked for.
  - **Himalayas:** the search API for "engineer", limited to roles open to the Home Region's country (which Himalayas counts as including worldwide roles), 5 pages of 20 per read, keyed by `guid`. Unrestricted Postings count as worldwide. Searching without a country would see only a small slice of a day's roles (decided 2026-11-08).
  - **Jobicy:** the API with the engineering industry, keyed by `id`.
  - **Hacker News "Who is hiring":** the official Firebase API. Find the latest "Ask HN: Who is hiring?" story among the `whoishiring` account's 10 newest submissions; each live top-level comment is a Posting keyed by comment ID. Deleted or dead comments are skipped, and so are job seekers' comments, whose first line opens "I'm" or "I am" without mentioning hiring (owner's choice, 2026-11-09). Only comments not already remembered are read, so after a thread's first read (about 250 comments) a Check reads a few dozen. The title, company and locations come from the comment's first line, with the HTML decoded: the first `|`-separated part is the company, and the rest are sorted into roles, places (countries, regions, common cities, remote or onsite, US state codes) and details (pay, contract type, links). A line without `|` is all title, with places read from its dash-separated pieces. The whole comment is kept as the Posting's full text.
- **Link recognition** turns a pasted link into a Source kind plus its board identifier. It covers the common Greenhouse, Lever and Ashby URL forms (job-board pages, individual job pages and API URLs). Anything else is refused.
- **Posting identity** is the Source plus the Source's own ID for the Posting. "New" means an unseen identity, never a date comparison.
- **Remote-jobs feeds that list only their newest roles** (Remote OK, Jobicy, Himalayas) close a Posting that drops out of the read, as story 27 says, even if it is still open on the Source (decided 2026-11-08).
- **Fetch Allowance** belongs to each Source kind: Remotive at most one read every 6 hours (about 4 a day), and Jobicy at most one an hour. The rest have none stated, so no warning applies. Only Check Now can exceed an allowance; Daily Checks never do.
- **Failing Sources:** a Source becomes failing after 2 consecutive failed reads. These count as failures: a transport error, a non-success status, or a response that can't be parsed. A Check Now read counts the same as a Daily Check read.
- **The Location Filter** works on a normalised list of locations per Posting.
  - **Open to my region** accepts a location when it is:
    - a worldwide term, or
    - a region word naming a region that contains the Home Region, matched as a whole term, so "South Africa" is never read as the region "Africa", or
    - the Home Region's country or city.
  - Any location that names another country is rejected under this option.
  - A Posting with no locations, or only plain "Remote", is No Stated Location and follows the toggle.
  - **Any remote** accepts Postings whose location or structured remote flag says remote.
  - **Anywhere** accepts everything.
- **Role Filter:** case-insensitive, whole-word matching on the title. A Posting matches if any include term matches and no exclude term does. The default lists are as in stories 31–32.
- **Notification rules:**
  - exactly one new Match leads to a single notification
  - two or more lead to one summary
  - zero leads to none
  - Baseline Postings, and Postings that start matching after a filter change, never notify
- **Persistence:** SwiftData in the app shell, behind Watcher core's store interface. Closed Postings are purged 30 days after they close.
- **Scheduling:** the app shell uses `NSBackgroundActivityScheduler` (or an equivalent energy-aware mechanism) to wake near the chosen time and on system wake. It asks Watcher core whether today's Daily Check is still due; that "due" logic lives in the core, keyed by the injected clock.
- **Launch at login:** `SMAppService.mainApp`, on by default and switchable in settings.
- **Notifications:** `UNUserNotificationCenter`. Clicking one opens either the Posting's URL or the app's list, depending on whether it was a single or a summary notification.
- **Recommended starting Sources** are seeded on first run only. The company tokens were verified live on 2026-11-08 (see `docs/research/company-boards.txt`): Canonical (Greenhouse `canonical`), Supabase (Ashby `supabase`), Zapier (Ashby `zapier`), Oyster (Ashby `oyster`), PostHog (Ashby `posthog`), Automattic (Greenhouse `automatticcareers`), Wikimedia (Greenhouse `wikimedia`) and Sourcegraph (Greenhouse `sourcegraph91`).

## Testing Decisions

- **One seam: Watcher core's interface.** Tests drive it the way the app shell does: add Sources, run Checks, change filters. They assert only on what it returns: Matches, notifications to send, Source health and warnings. No test reaches into a Source kind's internals or the store's layout.
- **Recorded responses.** Tests use saved sample responses for every Source kind, served by the fake HTTP transport. The coding agent's network can't reach the job boards, so the owner captures the real samples once from their Mac with a small capture script. Hand-written fixtures fill in edge cases.
- **A fake clock** drives Daily Check timing, Fetch Allowance windows and the 30-day purge.
- **Behaviour covered by tests:**
  - adding a Source produces a Baseline with no notification
  - a later Check with one extra Posting gives a single notification, and three extra give a summary
  - a Posting disappears and becomes Closed, reappears without notifying, and is purged after 30 days
  - two consecutive failures make a Source failing with exactly one notification, and a success clears it
  - Check Now preview lists Remotive within 6 hours and Jobicy within 1 hour of their last reads
  - link recognition, both accepted and refused
  - the Location Filter edge cases: "South Africa (Remote)" rejected, "EMEA" accepted, "Remote, Global" accepted, plain "Remote" follows the toggle, and multi-location "any qualifies"
  - Role Filter word boundaries and excludes
  - filter changes re-evaluate stored Postings without notifying
  - Hacker News first-line parsing
- **Prior art:** none in the repo yet. The first ticket sets the pattern with Swift Testing in the package.
- **Not covered by automated tests:** the app shell (menu bar, real notifications, scheduling, launch at login). The owner verifies it by running the app, following a short manual checklist in each relevant ticket. The owner runs `swift test` and Xcode builds and reports failures, because the coding agent can't run Xcode (ADR 0001).

## Out of Scope

- Tracking applications, notes or status beyond Read/Hidden.
- Email, phone, push or any other off-Mac alerts. No server, account or sync.
- Merging the same role across Sources.
- A seniority filter, and per-Source filters.
- Scraping arbitrary pages, or a generic "watch any page" Source kind.
- LinkedIn, Indeed, Glassdoor, Jobberman, BrighterMonday and other Sources whose terms forbid automated access.
- Workable, SmartRecruiters, BambooHR and other company-board systems. They're candidates for a later Source kind, which is likely where African tech companies' boards live.
- Distribution to anyone else: no notarisation, App Store or auto-update.

## Further Notes

- **The first build risk is notifications.** It hasn't been confirmed that `UNUserNotificationCenter` works from a locally ad-hoc-signed build. If it doesn't, sign with a free Apple ID Personal Team in Xcode.
- Remotive and Jobicy delay or window their feeds, so their "new" can be hours to a day late. This is accepted.
- Attribution and link-back terms (We Work Remotely, Remote OK, Remotive, Himalayas, Jobicy) are met by always opening the original Posting URL.
- Research: `docs/research/stack-and-job-sources.md` and `docs/research/company-boards.txt`. Vocabulary: `GLOSSARY.md`. Decisions: `docs/adr/`.
