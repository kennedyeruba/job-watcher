# 10: The Matches list: Unread, Read, Hidden

**What to build:** The list becomes the owner's daily inbox. Matches show title, company, location, Source and when first seen, newest first, filterable by Source. Opening a Match marks it Read; the owner can mark Matches Read or Unread by hand, mark all Read, and hide a Match. The menu-bar icon shows the Unread count. Closed Postings show as closed.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Tests: Unread count reflects new Matches and drops when a Match is opened or marked Read; mark all Read zeroes it
- [ ] Tests: Hidden Matches are excluded from the list and the count; filtering by Source works
- [ ] Owner checklist: menu-bar icon shows the Unread count; open, mark, hide and filter all behave as described

Spec: `.scratch/job-watcher-v1/spec.md`
