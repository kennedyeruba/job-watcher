# job-watcher

A personal macOS app that monitors a handful of job-board links and notifies the owner when a new software engineering or developer role is posted.

## Agent skills

### Issue tracker

Issues and specs live as local markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`, recorded as a `Status:` line in each issue file. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## How builds and tests run

Git in this folder needs file-deletion permission (for its own lock files): request it for this folder before the first git command, or commits leave `.lock` files that break later git commands.


The coding agent cannot run Xcode, Swift or reach the job boards: its shell on the owner's Mac is a sandboxed Linux environment that can only read and write this folder, and its network blocks the job-board APIs. So:

- The agent writes code; the **owner** builds, tests and runs in Xcode on the Mac.
- Build and test output is written to log files under `.logs/` in this repo by a build step set up in ticket 01, so after the owner says "done" the agent reads the results there instead of asking for pasted errors. `.logs/` is git-ignored.
- In debug builds the app also writes its own log to `.logs/app.log`.
- Real Source responses for test fixtures are captured by the owner with the capture script (ticket 01) and saved in the repo.

## Review

`/code-review` enforces `CODING_STANDARDS.md`.
