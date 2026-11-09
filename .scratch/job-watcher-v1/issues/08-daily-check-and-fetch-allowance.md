# 08: Daily Check and Check Now Fetch Allowance warning

**What to build:** The Daily Check runs once a day at the owner's chosen time (default 8:00, set in settings). If the Mac was asleep or off, it runs at the next wake or app start; never more than one Daily Check per day. Watcher core decides whether today's Daily Check is due (from the injected clock); the app shell wakes via an energy-aware scheduler and on system wake and asks it. Check Now first previews which Sources would be read sooner than their Fetch Allowance permits; if none, it runs immediately; otherwise it warns, naming those Sources, with **Skip them** (default) and **Check anyway**. A Check continues when one Source fails, and the menu shows when a Check is running and when the last one finished.

**Blocked by:** 06

**Status:** ready-for-agent

- [x] Tests (fake clock): Daily Check is due at the chosen time, catches up after a missed time, and is not due twice in one day
- [x] Tests: Check Now preview lists Remotive within 6 hours and Jobicy within 1 hour of their last reads, and nothing otherwise
- [x] Tests: Skip them leaves those Sources unread; Check anyway reads them
- [ ] Owner checklist: set the time a few minutes ahead and see the Daily Check run; sleep through it and see it run on wake; trigger the Check Now warning

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent (from ticket 02's review):** `Watcher.checkNow()` is an actor method, but it awaits between `store.load()` and `store.save()`, so two overlapping Checks (a Daily Check firing during Check Now) could both treat the same Postings as new and notify twice, or one could overwrite the other's save. Today only the disabled Check Now button prevents overlap. Serialize Checks inside Watcher core when adding the Daily Check.

**2026-11-08, agent (from ticket 03):** Done there: `Watcher` now runs `checkNow()` and `setLocationFilter(_:)` one at a time, so overlapping Checks can no longer overwrite each other. Anything new that loads and saves state should use the same `beginExclusive()`/`endExclusive()`.

**2026-11-09, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. Decisions:
- **When the Daily Check is due:** at the chosen time on the day after the last Daily Check, or at the first chance after that. So a catch-up at 06:00 counts as that day's, and changing the time after today's Daily Check takes effect tomorrow. The very first Daily Check is due straight away. Check Now doesn't count as a Daily Check. Times of day use the Mac's calendar, which is injected so tests run in UTC.
- **Fetch Allowance** counts from a Source's last read attempt, successful or not, including the read when a Source is added. Each Source now remembers it (`lastRead`); records from before this ticket have none, so nothing is withheld until their next read. A Daily Check always skips Sources read too recently, and reports them in the result as `sourcesSkipped`.
- **Check Now** asks `checkNowPreview()` first. If nothing was read too recently it runs straight away; otherwise the popover shows each such Source and when it can be read again, with **Check anyway** and **Skip them** (the default button).
- **App shell:** a `DailyCheckScheduler` asks Watcher core at launch, 30 seconds after the Mac wakes, at the next due time (a timer with 30 seconds' tolerance), and every 15 minutes as an energy-aware fallback (`NSBackgroundActivityScheduler`). The popover shows "Checking…", the last Check and the next Daily Check. Settings has the Daily Check time.

**2026-11-09, agent:** `swift test` passes 120/120 and Xcode Product > Test passes (17:19). The owner's run so far (`.logs/app.log`, 16:45–17:21):
- The first Daily Check ran at launch (16:45) and set the next one for 2026-11-10 08:00. Each change of the time moved the next Daily Check to that time tomorrow, because today's had run.
- A second Check Now at 17:19 warned about Remotive and Jobicy. Skip them left both unread, read the rest, found 1 new Hacker News Match, and delivered its notification; clicking it opened the comment.
- Still to verify: the timer running the Daily Check at the chosen time, and a Daily Check running on wake after sleeping through it. Both need a day without a Daily Check yet, so tomorrow.
- Fixed: the log said "started" when a Check had already finished; it now logs one "ran" line at the end.
