# 09: Failing Sources

**What to build:** A Source that fails 2 consecutive reads (transport error, non-success status or unparseable response, Check Now included) becomes a Failing Source: it shows a failing badge in the Sources view and the Check returns exactly one Failing Source notification, with no repeats while it stays failing. A successful read returns it to normal. One Source failing never stops the rest of a Check.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Tests: one failure does not mark failing; two in a row does, with exactly one notification; a third failure sends none
- [ ] Tests: a success clears failing; failing again later notifies again
- [ ] Tests: a failing Source does not prevent Matches from other Sources in the same Check
- [ ] Owner checklist: add a Source with a bad board token and see it marked failing after two Checks

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-09, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. Each Source counts its failed reads in a row (`consecutiveFailures`, kept in its record). The read that makes it 2 also makes the Source failing and adds one notification ("Supabase is failing", or "3 Sources are failing" when several fail in the same Check), placed after any new-Match notification and opening the list. More failures send nothing, and a successful read resets the count. Every read counts, including Check Now's and the first read when a Source is added by link. Sources not read (turned off, or skipped for their Fetch Allowance) don't count. The Sources view shows a red "Failing" badge. For the checklist: adding a bad board token is its first failed read, so the first Check after that makes it failing.
