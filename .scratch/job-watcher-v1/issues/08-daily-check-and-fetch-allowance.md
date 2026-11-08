# 08: Daily Check and Check Now Fetch Allowance warning

**What to build:** The Daily Check runs once a day at the owner's chosen time (default 8:00, set in settings). If the Mac was asleep or off, it runs at the next wake or app start; never more than one Daily Check per day. Watcher core decides whether today's Daily Check is due (from the injected clock); the app shell wakes via an energy-aware scheduler and on system wake and asks it. Check Now first previews which Sources would be read sooner than their Fetch Allowance permits; if none, it runs immediately; otherwise it warns, naming those Sources, with **Skip them** (default) and **Check anyway**. A Check continues when one Source fails, and the menu shows when a Check is running and when the last one finished.

**Blocked by:** 06

**Status:** ready-for-agent

- [ ] Tests (fake clock): Daily Check is due at the chosen time, catches up after a missed time, and is not due twice in one day
- [ ] Tests: Check Now preview lists Remotive within 6 hours and Jobicy within 1 hour of their last reads, and nothing otherwise
- [ ] Tests: Skip them leaves those Sources unread; Check anyway reads them
- [ ] Owner checklist: set the time a few minutes ahead and see the Daily Check run; sleep through it and see it run on wake; trigger the Check Now warning

Spec: `.scratch/job-watcher-v1/spec.md`
