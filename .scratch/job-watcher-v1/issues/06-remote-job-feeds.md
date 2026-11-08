# 06: Remote-jobs feeds: We Work Remotely, Remote OK, Remotive, Himalayas, Jobicy

**What to build:** Adds the five remote-jobs Source kinds and seeds them on first run: We Work Remotely (programming RSS feeds, keyed by guid or link), Remote OK (JSON feed with a development tag), Remotive (software-development category, keyed by id), Himalayas (search API, keyed by guid) and Jobicy (engineering industry, keyed by id). Each feeds its structured location data into the Location Filter where present (Himalayas location restrictions, Remotive candidate-required location, Jobicy geo). Every Posting opens its original URL, meeting each feed's attribution and link-back terms. Each Source kind declares its Fetch Allowance (Remotive one read per 6 hours, Jobicy one per hour; none for the others) for ticket 08 to use.

**Blocked by:** 02, 03

**Status:** ready-for-agent

- [ ] Tests: a recorded fixture per feed (owner-captured) yields the expected Postings, IDs, titles, companies and locations
- [ ] Tests: structured location fields drive the Location Filter (e.g. a Himalayas role restricted to the US is rejected; a worldwide one accepted)
- [ ] Tests: each Source kind reports the Fetch Allowance above
- [ ] Owner checklist: Check Now returns Matches from each feed; clicking one opens the original posting

Spec: `.scratch/job-watcher-v1/spec.md`
