# Job Watcher

A small macOS menu-bar app that watches a set of job boards and tells you when a new software engineering or developer role appears that you can actually take. It runs entirely on your Mac: no server, no account.

Built for one owner in Accra, so it keeps only roles open to the owner's region by default; the Home Region is a setting.

## What it does

- **Reads a fixed set of Sources** through their official APIs and feeds. It never scrapes pages ([ADR 0002](docs/adr/0002-fixed-source-kinds-not-scraping.md)).
  - **Remote-jobs boards:** We Work Remotely, Remote OK, Remotive, Himalayas and Jobicy.
  - **Hacker News "Who is hiring":** follows the current month's thread automatically. Each top-level comment is one role, read from its first line.
  - **Company boards on Greenhouse, Lever and Ashby.** Eight are added on first run: Canonical, Supabase, Zapier, Oyster, PostHog, Automattic, Wikimedia and Sourcegraph. Add another by pasting its link.
- **Finds what's new:** a role counts as new the first time its ID is seen on a Source, whatever date it claims. The roles already on a Source when it's added are its Baseline, recorded without notifying.
- **Keeps only Matches**, the roles that pass both filters:
  - the **Role Filter**, editable include and exclude keywords matched as whole words in the title;
  - the **Location Filter**: *Open to my region* (the default), *Any remote* or *Anywhere*, plus a switch for roles with no stated location.
- **Checks once a day** at a time you choose (8:00 by default), catching up as soon as the Mac wakes if it slept through. **Check Now** runs a Check whenever you like. It warns first if Remotive or Jobicy would be read sooner than they allow.
- **Notifies you once per Check:** one notification for a single new Match, or a summary for several. A board that fails two Checks in a row is marked **Failing**, with one notification.
- **Works as an inbox:** the menu-bar icon shows the Unread count. In the list you can open, mark Read or Unread, mark all Read, hide a Match, filter by Source, and read Hacker News comments in full.
- **Starts at login** by default; you can switch that off in Settings.

The words above (Source, Posting, Match, Baseline, Check…) are defined in [GLOSSARY.md](GLOSSARY.md).

## Requirements

- macOS 26 (Tahoe) or later
- Xcode 27.2 or later (Swift 6.4)

The app is built and run locally with Xcode's automatic ad-hoc signature; it isn't notarised or distributed.

## Build and run

1. Open **`JobWatcher.xcworkspace`** at the repo root. Don't open the project inside `App/`: the workspace also holds the WatcherCore package, so Xcode can run its tests.
2. Choose the **JobWatcher** scheme and press Run. Xcode builds **Job Watcher.app**, which appears in the menu bar as a briefcase, with no Dock icon.
3. On first launch, allow notifications and approve the login item if macOS asks.

Launch at login opens the app from where Xcode built it, so keep that build in place.

## Tests

All the decision-making lives in **Watcher core** (`WatcherCore/`), a Swift package with no UI code. It's tested with Swift Testing through its public interface, using a fake transport, clock and store, against real responses recorded from each Source.

```sh
scripts/check.sh              # repo checks, then `swift test` in WatcherCore
```

Or use **Product > Test** in Xcode. To run the checks before every commit:

```sh
git config core.hooksPath .githooks
```

## Logs

Everything is written under `.logs/` (git-ignored):

| File | What |
|---|---|
| `check.log` | output of `scripts/check.sh` |
| `xcode-build.log`, `xcode-build-issues.log` | each Xcode build, in full and errors/warnings only |
| `xcode-test.log` | each Product > Test run (can take a few minutes to appear) |
| `app.log` | the app's own log in debug builds: every request, Check, notification and click |
| `capture.log` | output of the fixture capture script |

## Recorded responses

Tests use real responses saved in `WatcherCore/Tests/WatcherCoreTests/Fixtures/`. To refresh them on the Mac:

```sh
scripts/capture-fixtures.sh       # every Source
scripts/capture-fixtures.sh hn    # only fixtures whose name contains "hn"
```

Remotive allows only about four reads a day, so don't run the full capture more than twice a day. After re-capturing, update the values the tests pin. [The fixtures README](WatcherCore/Tests/WatcherCoreTests/Fixtures/README.md) lists each file.

## Layout

```
App/JobWatcher/          the app shell: menu bar, popover, settings, notifications, scheduling,
                         launch at login, SwiftData store, URLSession transport
WatcherCore/             Watcher core: Sources, filters, Checks, Matches, Daily Check timing
  Sources/WatcherCore/SourceKinds/   one reader per Source kind
  Tests/WatcherCoreTests/            tests and recorded fixtures
scripts/                 check.sh, capture-fixtures.sh, capture-hn.py, xcode-logs.sh,
                         probe-boards.mjs (one-off board research)
docs/adr/                architecture decisions
docs/research/           research behind the stack and the Sources
.scratch/job-watcher-v1/ the spec and its tickets
```

The app shell only shows and delivers what Watcher core returns; it makes no decisions of its own ([ADR 0001](docs/adr/0001-native-swift-menu-bar-app.md), [CODING_STANDARDS.md](CODING_STANDARDS.md)).

## Working on it

- [AGENTS.md](AGENTS.md): how the coding agent works in this repo.
- [CODING_STANDARDS.md](CODING_STANDARDS.md): the judgement calls code review checks.
- [`.scratch/job-watcher-v1/spec.md`](.scratch/job-watcher-v1/spec.md): the v1 spec. Each ticket in `issues/` records its decisions and how it was verified.
