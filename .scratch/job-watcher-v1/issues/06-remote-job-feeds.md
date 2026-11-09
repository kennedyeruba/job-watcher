# 06: Remote-jobs feeds: We Work Remotely, Remote OK, Remotive, Himalayas, Jobicy

**What to build:** Adds the five remote-jobs Source kinds and seeds them on first run: We Work Remotely (programming RSS feeds, keyed by guid or link), Remote OK (JSON feed with a development tag), Remotive (software-development category, keyed by id), Himalayas (search API, keyed by guid) and Jobicy (engineering industry, keyed by id). Each feeds its structured location data into the Location Filter where present (Himalayas location restrictions, Remotive candidate-required location, Jobicy geo). Every Posting opens its original URL, meeting each feed's attribution and link-back terms. Each Source kind declares its Fetch Allowance (Remotive one read per 6 hours, Jobicy one per hour; none for the others) for ticket 08 to use.

**Blocked by:** 02, 03

**Status:** done

- [x] Tests: a recorded fixture per feed (owner-captured) yields the expected Postings, IDs, titles, companies and locations
- [x] Tests: structured location fields drive the Location Filter (e.g. a Himalayas role restricted to the US is rejected; a worldwide one accepted)
- [x] Tests: each Source kind reports the Fetch Allowance above
- [x] Owner checklist: Check Now returns Matches from each feed; clicking one opens the original posting

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. The five remote-jobs boards are new Source kinds, seeded on first run after the company boards. An existing store gets them on its next launch, and a removed company board stays removed. Each one's Fetch Allowance shows in the Sources screen (Remotive once every 6 hours, Jobicy once an hour); ticket 08 will enforce it. Every Posting opens the board's own job page (Himalayas' `applicationLink` unchanged). Decisions:
- **One read, several requests:** We Work Remotely reads its 5 programming feeds (full-stack, back-end, front-end, programming, DevOps and sysadmin), and Himalayas 5 search pages. A read succeeds only if every request does. Otherwise a missing feed would close its Postings. A job in two feeds is one Posting.
- **Himalayas** searches "engineer" for roles open to the Home Region's country (owner's choice, 2026-11-08). Himalayas lists about 40 engineering roles an hour, but only about 20 a day open to Ghana. A role with no location restrictions counts as Worldwide.
- **Feeds that list only their newest roles** (Remote OK, Jobicy, Himalayas) close Postings that drop out of the read, as story 27 says (owner's choice, 2026-11-08). Spec updated.
- **We Work Remotely's locations:** its `country` list, when given, replaces its `region`, because several "Anywhere in the World" roles name only US or European countries. US states are ignored, since "Georgia" would read as the country.
- **Remotive:** the public API returned only 13 jobs from mixed categories on 2026-11-08, whatever category was asked for. My first capture used the wrong slug (`software-dev`); the right one is `software-development`.
- **Remote OK** serves some text as UTF-8 misread as Latin-1 ("Sothebyâs"), which is put right.
- **Adding back:** pasting any link on one of the five boards' sites adds that board back after it was removed. While it's a Source, the link is refused as a duplicate.
- Recorded fixtures (2026-11-08, 23:10 UTC) give these Matches under the default filter: We Work Remotely 66 (of 158 Postings), Remote OK 16 (all with no stated location), Remotive 3, Himalayas 14 (first page only), Jobicy 13. The expected values come from a Python port of both filters, which reproduces Canonical's pinned 108 / 87.

**2026-11-09, agent:** All acceptance criteria are met. After one test fix (the pre-ticket-05 store test also had to clear the seeded-Sources record), `swift test` passes 89/89 and Xcode Product > Test passes (14:57). The owner's run (`.logs/app.log`, 14:57–15:02):
- On launch, the existing store gained the five remote-jobs boards. The first Check read all 13 Sources, including WWR's 5 feeds and Himalayas' 5 pages. Every read returned 200 and none failed.
- Matches went from 127 to 278 (the new boards' Baselines), with no notification.
- Clicking WWR Matches opened their original postings on weworkremotely.com.
- An edit to the Role Filter and its undo re-applied to the stored Postings (252, then 278 Matches).
