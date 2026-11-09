# 07: Hacker News "Who is hiring"

**What to build:** Adds the Hacker News "Who is hiring" Source kind, seeded on first run. Each Check finds the latest "Ask HN: Who is hiring?" story from the whoishiring account via the official Firebase API and treats each top-level comment as a Posting keyed by comment ID. Title, company and location come from the comment's first line (typically `Company | Role | Location | Remote`), with HTML decoded; the Role Filter and Location Filter apply to that first line. When a new month's thread appears the Source follows it automatically, and the first Check of a new thread is not a Baseline (new comments notify). The full comment text is shown inside the app when the owner opens the Match.

**Blocked by:** 02, 03

**Status:** done

- [x] Tests: a recorded thread fixture yields one Posting per top-level comment, with first-line parsing for common formats and HTML entities
- [x] Tests: a new month's thread is followed automatically and its comments are New Postings
- [x] Tests: the filters apply to the first line only
- [x] Owner checklist: HN Matches appear; opening one shows its full text in the app

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-09, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. Hacker News "Who is hiring" is a new Source kind. It's seeded after the remote-jobs boards, and an existing store gets it on its next launch. Opening one of its Matches shows the comment's full text in the popover, with an "Open on Hacker News" button. Decisions:
- **A read is now an async routine**, not a fixed list of requests. For Hacker News it reads the account, its newest submissions until the "Who is hiring?" story, then only the comments not already remembered, 8 at a time. The first read of a thread is about 250 requests; later Checks read a few dozen. Any failed request fails the read. No hiring story among the 10 newest submissions counts as unreadable.
- **A new month's thread** is found by itself. Its comments are New Postings, so they notify. The old thread's Postings become Closed and are purged 30 days later.
- **First-line parsing** (`Company | Role | Location | …`): the first part is the company. The rest are roles, places or details (pay, contract type, links), and parts over 100 characters are prose and left out. Places named in a role's brackets count, as in "Frontend Developer (Remote, US only)". A line without `|` is all title, with its places read from dash-separated pieces ("Software Engineer — Remote — US Only"). The Role Filter judges the title and the Location Filter the places, so only the first line counts.
- **Known limits:** a role written only in the body, such as "Fly.io | REMOTE | Full time", isn't a Match. A place this doesn't recognise, such as a small city with no country, counts as No Stated Location.
- `scripts/capture-fixtures.sh hn` captures only Hacker News, through `scripts/capture-hn.py`.
- The recorded November thread (253 comments, 212 live) gives 16 Matches under the default filter, 7 with "no stated location" off, 64 under Any remote and 109 under Anywhere. The expected values come from a Python port of the parser and both filters.

**2026-11-09, agent:** All acceptance criteria are met. After one compile fix (the fetch closure has to escape into the comment-reading tasks), `swift test` passes 102/102 and Xcode Product > Test passes (15:23). The owner's run (`.logs/app.log`, 15:23–15:40):
- Check Now read every Source, including the November thread: 242 Hacker News requests, 0 Sources not read.
- Matches went from 278 to 294: the 16 Hacker News Matches the tests predict, recorded as the Baseline with no notification.
- Opening Voluntas' Match showed its full text in the app.

Follow-up from the owner's screenshot: a line without "|" that says "Acme is hiring …" now gives company Acme and the rest as the title, and a Match with no company or location no longer shows a blank second line. The recorded thread still gives 16 / 7 / 64 / 109 Matches. The counts above the list and on the Sources screen were added at the owner's request.

**2026-11-09, agent:** At the owner's request, job seekers' comments are no longer Postings: a first line that opens "I'm" or "I am" without mentioning hiring. The recorded thread loses 2 Postings, leaving 14 Matches under the default filter (7 with "no stated location" off, 62 under Any remote, 107 under Anywhere). Job seekers already remembered are left out of the next read too, so they become Closed Postings and are purged 30 days later.
