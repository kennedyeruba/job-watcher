# 01: Walking skeleton: Check Now on one company board

**What to build:** A native menu-bar app (no Dock icon, macOS 26) backed by a separate Watcher core Swift package, wired end to end for a single hard-coded Source: Canonical's Greenhouse company board. Pressing **Check Now** in the menu makes Watcher core read the board through the injected HTTP transport, turn the response into Postings, apply the default Role Filter (spec stories 31–33), and return the Matches; the menu lists them (title, company, location) and the app shell posts one macOS notification summarising the result. Clicking a Match opens its Posting URL.

This ticket also sets the patterns every later ticket follows: Watcher core's single interface as the test seam with fake transport, clock and store; Swift Testing in the package; and a small **capture script** the owner runs on their Mac to save real Source responses as test fixtures (the agent's network can't reach the job boards). It deliberately proves the riskiest assumptions first: the project builds in Xcode 27.2, and `UNUserNotificationCenter` delivers from the locally ad-hoc-signed build (fall back to a free Personal Team signature if not, and record which in ADR 0001).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] `swift test` passes in the Watcher core package, with tests driven only through Watcher core's interface
- [x] A recorded Greenhouse fixture (captured by the owner with the capture script) yields the expected Postings and Matches in tests
- [x] Role Filter tests cover whole-word, case-insensitive matching and the default include/exclude lists
- [x] Owner checklist: app builds and runs from Xcode; menu-bar icon appears with no Dock icon; Check Now lists Canonical Matches; a notification appears; clicking a Match opens it in the browser
- [x] Building and testing in Xcode writes the full build and test output to `.logs/` in the repo, and debug builds write the app's own log to `.logs/app.log`, so the agent can read results without the owner pasting them
- [x] `scripts/check.sh` fails if any Watcher core source imports SwiftUI, AppKit, UserNotifications or ServiceManagement (a plain text check the agent can run without Swift), and runs `swift test` when Swift is available; it is wired as a git pre-commit hook
- [x] AGENTS.md notes how to run tests and the capture script

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent:** The code is written but has never been compiled: neither of the agent's shells has Swift. Watcher core (`WatcherCore/`) is a Swift package with Swift Testing tests that go through `Watcher` with a fake transport, clock and store. The app shell is in `App/`. `scripts/check.sh` passes its text check here. The owner's next steps:

1. Run `scripts/capture-fixtures.sh` (saves `greenhouse-canonical.json`).
2. Run `scripts/check.sh` (or Product > Test in Xcode) and say "done"; the agent reads `.logs/`.
3. Build and run in Xcode and work through the checklist above. If no notification appears, set a Personal Team under Signing & Capabilities and record which signing worked in ADR 0001.

For now `MemoryStore` keeps state only until the app quits; ticket 02 adds SwiftData. Ticket 02 also replaces the walking skeleton's notification rule ("always one notification") with the new-Match rules.

**2026-11-08, agent:** Owner verified at 21:06: the app runs from Xcode with a menu-bar icon and no Dock icon; Check Now lists Canonical's 108 Matches; a notification appears once permission is granted in System Settings (clicking the summary does nothing visible yet, see ticket 02); clicking a Match opens it; `.logs/app.log` and `.logs/xcode-build.log` are written. Signing uses the owner's Apple Development team (ADR 0001). Recorded-fixture test pinned to 108 Matches passes (`swift test`, 21:16). Product > Test in Xcode passes 14/14 and `.logs/xcode-test.log` is written (21:25). Xcode only offers the package's tests to the app scheme when both are in a workspace, so `JobWatcher.xcworkspace` was added.

**2026-11-08, agent:** All acceptance criteria are met. The triage vocabulary has no "done" label, so the Status line is unchanged.
