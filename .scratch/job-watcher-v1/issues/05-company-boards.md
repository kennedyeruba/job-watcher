# 05: Company boards: Lever, Ashby and add-by-link

**What to build:** Adds the Lever and Ashby Source kinds (Ashby keyed by Posting URL, Lever using its location fields and workplace type, Ashby using its remote flag and secondary locations) and lets the owner manage Sources: paste a Greenhouse, Lever or Ashby link (board page, job page or API URL) to add that company board; unsupported links are refused with a message naming the supported Source kinds; a duplicate Source is refused; Sources can be removed or turned off. On first run the eight recommended company boards are seeded: Canonical (Greenhouse canonical), Supabase (Ashby supabase), Zapier (Ashby zapier), Oyster (Ashby oyster), PostHog (Ashby posthog), Automattic (Greenhouse automatticcareers), Wikimedia (Greenhouse wikimedia), Sourcegraph (Greenhouse sourcegraph91). A Sources view lists each Source with its name, Source kind and last successful Check.

**Blocked by:** 02

**Status:** ready-for-agent

- [x] Tests: link recognition accepts the common Greenhouse, Lever and Ashby URL forms and refuses others with the supported-kinds message
- [x] Tests: adding a duplicate Source is refused; a turned-off Source is skipped by Checks and keeps its history; removing a Source removes its Matches
- [x] Tests: recorded Lever and Ashby fixtures (owner-captured) yield the expected Postings, IDs and locations
- [x] Tests: seeding happens on first run only
- [x] Owner checklist: paste a real board link and see it added and checked; the Sources view shows the eight seeded boards

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent:** Implemented. Sources are stored with an on/off switch and their last successful read. The eight recommended boards are seeded on first run, and an existing store keeps Canonical's Baseline. Lever and Ashby are new Source kinds; their remote flags count under Any remote. Adding a link reads that board straight away and records its Baseline; no full Check runs. A Sources screen in the popover lists the boards and adds, turns off and removes them. Decisions:
- **Ashby key:** the job's `id`, not its URL (the spec has been updated). The API returns a stable `id`, and the URL would change if a company renamed its board, which would make every role look new.
- **Not recognised:** EU-hosted Lever and Greenhouse links are refused with their own message, because their APIs are on other hosts. Company career pages with `gh_jid` or `ashby_jid` are refused as unsupported links, since no board name can be read from them.
- Sources added by link are named from their token ("duck-duck-go" becomes "Duck Duck Go"); there's no renaming yet.
- Recorded fixtures (captured 2026-11-08) give these Matches under the default filter: Supabase 27, Zapier 2, DuckDuckGo 1, Spotify 0 (14 under Any remote), Lever's demo board 0 (1 under Any remote).

**2026-11-08, agent:** All acceptance criteria are met. `swift test` passes 71/71 and Xcode Product > Test passes (22:45). The owner's run (`.logs/app.log`, 22:45–22:49):
- The first Check read all eight seeded boards: 126 Matches, no notification. Canonical kept its Baseline.
- Adding `https://jobs.ashbyhq.com/duck-duck-go` read it straight away: 127 Matches.
- With Zapier turned off, the next Check skipped it and kept its Matches.
- Removing Zapier removed its 2 Matches (125), and a relaunch kept that.
