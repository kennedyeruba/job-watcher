# 09: Failing Sources

**What to build:** A Source that fails 2 consecutive reads (transport error, non-success status or unparseable response, Check Now included) becomes a Failing Source: it shows a failing badge in the Sources view and the Check returns exactly one Failing Source notification, with no repeats while it stays failing. A successful read returns it to normal. One Source failing never stops the rest of a Check.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Tests: one failure does not mark failing; two in a row does, with exactly one notification; a third failure sends none
- [ ] Tests: a success clears failing; failing again later notifies again
- [ ] Tests: a failing Source does not prevent Matches from other Sources in the same Check
- [ ] Owner checklist: add a Source with a bad board token and see it marked failing after two Checks

Spec: `.scratch/job-watcher-v1/spec.md`
