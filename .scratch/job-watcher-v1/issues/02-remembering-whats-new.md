# 02: Remembering what's new: Baselines, New and Closed Postings, notifications

**What to build:** job-watcher remembers what it has seen across restarts. Adding a Source records its current Postings as a Baseline without notifying (Baseline Matches appear as Read). Each later Check finds New Postings by unseen ID (never by date), marks Postings that vanish as Closed Postings (kept and shown as closed), reopens a Closed Posting that reappears without notifying, and clears Closed Postings 30 days after they closed. Each Check returns the notifications to send: one single notification for exactly one new Match (title, company, location; click opens the Posting), one summary ("N new roles · M Sources"; click opens the list) for two or more, none for zero. Persistence uses SwiftData in the app shell behind Watcher core's store interface.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Tests (through the seam, with fake clock and store): first Check of a Source creates a Baseline and no notification
- [ ] Tests: one extra Posting → single notification; three extra → one summary; none → no notification
- [ ] Tests: a Posting disappearing becomes Closed; reappearing reopens it with no notification; it is purged 30 days after closing
- [ ] Tests: a reposted role with a new ID is a New Posting
- [ ] Owner checklist: quit and relaunch keeps the list; a second Check Now with no changes sends no notification

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent (from ticket 01):** Right now, clicking a summary notification only calls `NSApp.activate()`, which does nothing visible for a menu-bar app; the owner confirmed nothing appears. SwiftUI's `MenuBarExtra` has no public API to open its window from code, so "click opens the list" (story 49) needs a decision. Options: drive the status item from AppKit (`NSStatusItem` plus an `NSPopover` that hosts the SwiftUI list, opened from the click handler), or open the list as a separate SwiftUI `Window` scene with `openWindow`.
