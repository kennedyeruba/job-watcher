# job-watcher

A personal macOS app that monitors a handful of job-board links and notifies the owner when a new software engineering or developer role is posted.

## Agent skills

### Issue tracker

Issues and specs live as local markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`, plus `done`, recorded as a `Status:` line in each issue file. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## How builds and tests run

Git in this folder needs file-deletion permission (for its own lock files): request it for this folder before the first git command, or commits leave `.lock` files that break later git commands.

The coding agent cannot run Xcode, Swift or reach the job boards: its shell on the owner's Mac is a sandboxed Linux environment that can only read and write this folder, and its network blocks the job-board APIs. So:

- The agent writes code; the **owner** builds, tests and runs in Xcode on the Mac.
- Build and test output is written to log files under `.logs/` in this repo by a build step set up in ticket 01, so after the owner says "done" the agent reads the results there instead of asking for pasted errors. `.logs/` is git-ignored.
- In debug builds the app also writes its own log to `.logs/app.log`.
- Real Source responses for test fixtures are captured by the owner with the capture script (ticket 01) and saved in the repo. Re-checked 2026-11-08: all nine job-board domains get a 403 on CONNECT from both the agent's cloud shell and its shell on the Mac.

### Commands

- **Checks and tests:** `scripts/check.sh` fails if Watcher core imports SwiftUI, AppKit, UserNotifications or ServiceManagement (a text check the agent can run), then runs `swift test` in `WatcherCore/` when Swift is installed. Output: `.logs/check.log`. It is the pre-commit hook; enable it once per clone with `git config core.hooksPath .githooks`.
- **Xcode:** open `JobWatcher.xcworkspace` at the repo root (not the project inside `App/`), scheme `JobWatcher`. The workspace holds the app project and the WatcherCore package, which is how Xcode offers the package's tests to the app's scheme. The scheme's pre- and post-actions (`scripts/xcode-logs.sh`) copy each build's log to `.logs/xcode-build.log` (errors and warnings alone in `.logs/xcode-build-issues.log`), and Product > Test, which runs Watcher core's tests, to `.logs/xcode-test.log`. The build log appears seconds after Xcode finishes; the test results can take up to about three minutes.
- **App log:** debug builds append to `.logs/app.log`.
- **Fixtures:** the owner runs `scripts/capture-fixtures.sh` to save real responses to `WatcherCore/Tests/WatcherCoreTests/Fixtures/` (log: `.logs/capture.log`). For a new Source kind, add its lines to the script's `fixtures` list *first* and ask the owner to run it while you write the code; then pin the tests to what the captured data gives.

## Review

`/code-review` enforces `CODING_STANDARDS.md`.
