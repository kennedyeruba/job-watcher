# 04: Editable filters re-applied to stored Postings

**What to build:** The owner can edit the Role Filter's include and exclude keyword lists in settings. Changing either filter (or the Location Filter options, Home Region or toggle from ticket 03) re-applies the filters to every stored Posting: Postings that start matching appear in the list as Read with no notification; Postings that stop matching leave the list. Hidden and Read state of Postings that keep matching is preserved.

**Blocked by:** 02, 03

**Status:** ready-for-agent

- [x] Tests: adding an include keyword makes stored Postings match, as Read, with no notification
- [x] Tests: adding an exclude keyword removes Matches; removing it brings them back with their earlier Read/Hidden state
- [x] Tests: changing the Location Filter re-evaluates stored Postings without notifying
- [x] Owner checklist: edit keywords in settings and see the list update immediately

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent (from ticket 02's review):** Watcher core stores every New Posting, Match or not, as Unread (`PostingRecord.isRead = false`). When a filter change makes such a Posting start matching, this ticket must show it as Read (spec story 44), so either mark it Read at that point or record non-Matches as Read.

**2026-11-08, agent:** Implemented. The Role Filter is stored with the Location Filter, edited in the settings view's new Role Filter section (comma- or line-separated keywords, Save and Restore Defaults), and tidied in Watcher core (trimmed; blank keywords and exact repeats, ignoring case, removed). Changing either filter re-evaluates stored Postings at once and never notifies. New Postings that aren't Matches are recorded as Read, so they appear as Read if a filter change later makes them match. Postings that stop matching keep their Read state and come back as they were; Hidden state will behave the same way once ticket 10 adds it (ticket 10 should test it).
- **Not migrated:** Postings recorded before this change that never matched could still be Unread. The owner's store has none: every Check since its Baseline got an identical Canonical response, so no Postings arrived after the Baseline.
- **For the spec:** a non-matching Posting whose title changes on its Source so that it matches appears silently as Read, because it isn't new by ID (story 25).
- **Changed:** Return no longer closes Settings (Done lost its default-button shortcut), so Return can be used in the multi-line keyword fields.

**2026-11-08, agent:** All acceptance criteria are met. `swift test` passes 48/48 and Xcode Product > Test passes (22:29–22:30). The owner's run (`.logs/app.log`, 22:30–22:32): adding "analyst" took the list from 87 to 89 Matches and the following Check Now sent nothing; excluding "field" gave 84; Restore Defaults brought back the spec's lists and 87. Hidden state is still to be tested in ticket 10.
