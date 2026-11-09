# 10: The Matches list: Unread, Read, Hidden

**What to build:** The list becomes the owner's daily inbox. Matches show title, company, location, Source and when first seen, newest first, filterable by Source. Opening a Match marks it Read; the owner can mark Matches Read or Unread by hand, mark all Read, and hide a Match. The menu-bar icon shows the Unread count. Closed Postings show as closed.

**Blocked by:** 02

**Status:** done

- [x] Tests: Unread count reflects new Matches and drops when a Match is opened or marked Read; mark all Read zeroes it
- [x] Tests: Hidden Matches are excluded from the list and the count; filtering by Source works
- [x] Owner checklist: menu-bar icon shows the Unread count; open, mark, hide and filter all behave as described

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-09, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. Watcher core gains `matches(of:)` (one Source or all), `unreadCount()`, `markRead`, `markUnread`, `markAllRead(of:)` and `hide`. A Hidden Match leaves the list, the Unread count and the per-Source Match count for good, even when its Source lists it again; it is still counted as an open Posting. There's no way to unhide yet. Mark all Read applies to the list as filtered. The popover gains a Source menu ("All Sources" or one Source) and a Mark all Read button. Each row shows title, company and location, then the Source and when the Match was first seen. Clicking opens the Match (Hacker News shows its text) and marks it Read. The dot toggles Read, and hovering shows an eye-slash button that hides the Match; right-click has the same actions. Closed Postings stay struck through with "Closed". The menu-bar icon shows the Unread count beside it, and nothing when there are none.

**2026-11-09, agent:** All acceptance criteria are met. `swift test` passes 135/135 and Xcode Product > Test passes (18:32). The owner's run (`.logs/app.log`, 18:32–18:35):
- The menu-bar icon started with 1 Unread (a Hacker News Match from the 17:20 Check). Marking Matches Unread and Read with the dot moved the count up and down between 0 and 2.
- Hiding a Hacker News Match took the list from 286 to 285.
- Opening a Hacker News Match's text, and opening an Oyster Match's link, each marked it Read.
- Filtering by PostHog (2), Automattic (2), Oyster (1) and We Work Remotely (61), then back to all Sources (285), showed each Source's Matches.
- Mark all Read wasn't used in the run, because nothing was Unread by then; the tests cover it.
