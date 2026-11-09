# 10: The Matches list: Unread, Read, Hidden

**What to build:** The list becomes the owner's daily inbox. Matches show title, company, location, Source and when first seen, newest first, filterable by Source. Opening a Match marks it Read; the owner can mark Matches Read or Unread by hand, mark all Read, and hide a Match. The menu-bar icon shows the Unread count. Closed Postings show as closed.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Tests: Unread count reflects new Matches and drops when a Match is opened or marked Read; mark all Read zeroes it
- [ ] Tests: Hidden Matches are excluded from the list and the count; filtering by Source works
- [ ] Owner checklist: menu-bar icon shows the Unread count; open, mark, hide and filter all behave as described

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-09, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. Watcher core gains `matches(of:)` (one Source or all), `unreadCount()`, `markRead`, `markUnread`, `markAllRead(of:)` and `hide`. A Hidden Match leaves the list, the Unread count and the per-Source Match count for good, even when its Source lists it again; it is still counted as an open Posting. There's no way to unhide yet. Mark all Read applies to the list as filtered. The popover gains a Source menu ("All Sources" or one Source) and a Mark all Read button. Each row shows title, company and location, then the Source and when the Match was first seen. Clicking opens the Match (Hacker News shows its text) and marks it Read. The dot toggles Read, and hovering shows an eye-slash button that hides the Match; right-click has the same actions. Closed Postings stay struck through with "Closed". The menu-bar icon shows the Unread count beside it, and nothing when there are none.
