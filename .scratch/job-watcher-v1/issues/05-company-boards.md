# 05: Company boards: Lever, Ashby and add-by-link

**What to build:** Adds the Lever and Ashby Source kinds (Ashby keyed by Posting URL, Lever using its location fields and workplace type, Ashby using its remote flag and secondary locations) and lets the owner manage Sources: paste a Greenhouse, Lever or Ashby link (board page, job page or API URL) to add that company board; unsupported links are refused with a message naming the supported Source kinds; a duplicate Source is refused; Sources can be removed or turned off. On first run the eight recommended company boards are seeded: Canonical (Greenhouse canonical), Supabase (Ashby supabase), Zapier (Ashby zapier), Oyster (Ashby oyster), PostHog (Ashby posthog), Automattic (Greenhouse automatticcareers), Wikimedia (Greenhouse wikimedia), Sourcegraph (Greenhouse sourcegraph91). A Sources view lists each Source with its name, Source kind and last successful Check.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Tests: link recognition accepts the common Greenhouse, Lever and Ashby URL forms and refuses others with the supported-kinds message
- [ ] Tests: adding a duplicate Source is refused; a turned-off Source is skipped by Checks and keeps its history; removing a Source removes its Matches
- [ ] Tests: recorded Lever and Ashby fixtures (owner-captured) yield the expected Postings, IDs and locations
- [ ] Tests: seeding happens on first run only
- [ ] Owner checklist: paste a real board link and see it added and checked; the Sources view shows the eight seeded boards

Spec: `.scratch/job-watcher-v1/spec.md`
