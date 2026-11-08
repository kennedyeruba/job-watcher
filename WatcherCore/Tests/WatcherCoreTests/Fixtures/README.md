# Recorded Source responses

Real responses saved by `scripts/capture-fixtures.sh`, which the owner runs on the Mac (the coding agent's network can't reach the job boards). Tests read them by path through the fake transport. Re-run the script to refresh them, then update the expected values pinned in `RecordedFixtureTests` (current capture: 2026-11-08, 316 Postings, 108 Matches).

| File | Source |
|---|---|
| `greenhouse-canonical.json` | `https://boards-api.greenhouse.io/v1/boards/canonical/jobs` |
| `lever-leverdemo.json` | `https://api.lever.co/v0/postings/leverdemo?mode=json` (Lever's demo board) |
| `lever-spotify.json` | `https://api.lever.co/v0/postings/spotify?mode=json` |
| `ashby-supabase.json` | `https://api.ashbyhq.com/posting-api/job-board/supabase` |
| `ashby-zapier.json` | `https://api.ashbyhq.com/posting-api/job-board/zapier` |
| `ashby-duck-duck-go.json` | `https://api.ashbyhq.com/posting-api/job-board/duck-duck-go` (many country-restricted locations) |
