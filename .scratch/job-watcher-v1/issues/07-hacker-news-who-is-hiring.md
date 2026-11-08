# 07: Hacker News "Who is hiring"

**What to build:** Adds the Hacker News "Who is hiring" Source kind, seeded on first run. Each Check finds the latest "Ask HN: Who is hiring?" story from the whoishiring account via the official Firebase API and treats each top-level comment as a Posting keyed by comment ID. Title, company and location come from the comment's first line (typically `Company | Role | Location | Remote`), with HTML decoded; the Role Filter and Location Filter apply to that first line. When a new month's thread appears the Source follows it automatically, and the first Check of a new thread is not a Baseline (new comments notify). The full comment text is shown inside the app when the owner opens the Match.

**Blocked by:** 02, 03

**Status:** ready-for-agent

- [ ] Tests: a recorded thread fixture yields one Posting per top-level comment, with first-line parsing for common formats and HTML entities
- [ ] Tests: a new month's thread is followed automatically and its comments are New Postings
- [ ] Tests: the filters apply to the first line only
- [ ] Owner checklist: HN Matches appear; opening one shows its full text in the app

Spec: `.scratch/job-watcher-v1/spec.md`
