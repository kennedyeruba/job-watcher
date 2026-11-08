# 02: Remembering what's new: Baselines, New and Closed Postings, notifications

**What to build:** job-watcher remembers what it has seen across restarts. Adding a Source records its current Postings as a Baseline without notifying (Baseline Matches appear as Read). Each later Check finds New Postings by unseen ID (never by date), marks Postings that vanish as Closed Postings (kept and shown as closed), reopens a Closed Posting that reappears without notifying, and clears Closed Postings 30 days after they closed. Each Check returns the notifications to send: one single notification for exactly one new Match (title, company, location; click opens the Posting), one summary ("N new roles · M Sources"; click opens the list) for two or more, none for zero. Persistence uses SwiftData in the app shell behind Watcher core's store interface.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Tests (through the seam, with fake clock and store): first Check of a Source creates a Baseline and no notification
- [x] Tests: one extra Posting → single notification; three extra → one summary; none → no notification
- [x] Tests: a Posting disappearing becomes Closed; reappearing reopens it with no notification; it is purged 30 days after closing
- [x] Tests: a reposted role with a new ID is a New Posting
- [x] Owner checklist: quit and relaunch keeps the list; a second Check Now with no changes sends no notification

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent (from ticket 01):** Right now, clicking a summary notification only calls `NSApp.activate()`, which does nothing visible for a menu-bar app; the owner confirmed nothing appears. SwiftUI's `MenuBarExtra` has no public API to open its window from code, so "click opens the list" (story 49) needs a decision. Options: drive the status item from AppKit (`NSStatusItem` plus an `NSPopover` that hosts the SwiftUI list, opened from the click handler), or open the list as a separate SwiftUI `Window` scene with `openWindow`.

**2026-11-08, agent:** The owner chose the AppKit popover (recorded in ADR 0001). Implemented:
- Watcher core keeps every Posting it has seen as a `PostingRecord` in `WatcherState`. A Source's first successful read is its Baseline (recorded as Read, no notification). A Check finds New Postings by unseen ID, closes missing ones, reopens returning ones and purges them 30 days after closing. It returns `newMatches` and `notifications` (single, summary or none). `Watcher.matches()` lists remembered Matches, newest first.
- The app shell persists through `SwiftDataStore` at `~/Library/Application Support/job-watcher/JobWatcher.store`, loads the list at launch, and opens the list popover when a summary notification is clicked.
- A failed read neither closes Postings nor counts as the Baseline.
- Owner checklist, to run after `scripts/check.sh` passes: the first Check Now sends no notification and lists Canonical's Matches as Read; a second Check Now sends none; quitting and relaunching keeps the list; clicking a summary notification opens the list. A summary needs real new Postings on Canonical, so it may not be testable on demand.
- Review fixes: notifications are delivered before the list refreshes; an empty first read is not taken as the Baseline (test added); clicking the icon while the list is open closes it. Noted for later tickets: non-Match Postings are stored Unread (ticket 04), and overlapping Checks aren't serialized (ticket 08). A purged Posting that reappears counts as new and notifies; the spec only says a *Closed* Posting reopens silently.

**2026-11-08, agent:** All acceptance criteria are met. `swift test` passes 25/25 and Xcode Product > Test passes (21:52). The owner's run at 21:52–22:01 (`.logs/app.log`): the first Check Now recorded 108 Matches as the Baseline with no notification; a second Check Now sent none; five relaunches each reloaded the 108 Matches. The owner reported no problems with the Read display or the icon toggling the list. Not yet seen live: clicking a summary notification to open the list, because that needs Canonical to post two or more new matching roles.
