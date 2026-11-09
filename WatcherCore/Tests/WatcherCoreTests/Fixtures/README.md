# Recorded Source responses

Real responses saved by `scripts/capture-fixtures.sh`, which the owner runs on the Mac (the coding agent's network can't reach the job boards). Tests read them by path through the fake transport. Re-run the script to refresh them, then update the expected values pinned in `RecordedFixtureTests`, `CompanyBoardFixtureTests`, `RemoteJobBoardTests` and `HackerNewsTests` (company boards captured 2026-11-08; remote-jobs boards captured 2026-11-08 at 23:10 UTC). Remotive allows only about 4 reads a day, so run the whole script at most twice a day; `scripts/capture-fixtures.sh hn` captures only Hacker News.

| File | Source |
|---|---|
| `greenhouse-canonical.json` | `https://boards-api.greenhouse.io/v1/boards/canonical/jobs` |
| `lever-leverdemo.json` | `https://api.lever.co/v0/postings/leverdemo?mode=json` (Lever's demo board) |
| `lever-spotify.json` | `https://api.lever.co/v0/postings/spotify?mode=json` |
| `ashby-supabase.json` | `https://api.ashbyhq.com/posting-api/job-board/supabase` |
| `ashby-zapier.json` | `https://api.ashbyhq.com/posting-api/job-board/zapier` |
| `ashby-duck-duck-go.json` | `https://api.ashbyhq.com/posting-api/job-board/duck-duck-go` (many country-restricted locations) |
| `wwr-full-stack-programming.rss`, `wwr-back-end-programming.rss`, `wwr-front-end-programming.rss`, `wwr-programming.rss`, `wwr-devops-sysadmin.rss` | `https://weworkremotely.com/categories/<feed>.rss`, the five feeds one We Work Remotely read sends |
| `remoteok-dev.json` | `https://remoteok.com/api?tag=dev` (first entry is the legal notice) |
| `remotive-software-development.json` | `https://remotive.com/api/remote-jobs?category=software-development` (only 13 jobs, from mixed categories) |
| `himalayas-ghana-engineer-1.json` | `https://himalayas.app/jobs/api/search?q=engineer&country=Ghana&sort=recent&page=1` (pages 2–5 are answered empty in tests) |
| `jobicy-engineering.json` | `https://jobicy.com/api/jobs?industry=engineering&count=100` |
| `hn-whoishiring.json` | Hacker News: `{"user": <user/whoishiring.json>, "items": {"<id>": <item/<id>.json>}}` with the "Ask HN: Who is hiring? (November 2026)" story (50338728) and its 253 top-level comments, saved by `scripts/capture-hn.py` on 2026-11-09 |
