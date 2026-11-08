# Coding standards

Read by `/code-review`. Mechanical rules live in `scripts/check.sh`, not here; these are the judgement calls.

## Domain language

Name types, properties, functions and tests with the terms in `GLOSSARY.md` (Source, Source kind, Posting, Match, Baseline, Check, Fetch Allowance…). Read state is `Unread` / `Read`; "new" refers only to a New Posting.

## Where decisions live

Every decision (what is new, what matches, what to notify, when a Check is due, when a Source is failing) is made in Watcher core and returned as plain data. The app shell displays and delivers what Watcher core returns and contains no branching on domain rules.

## Tests

Tests drive Watcher core through its public interface with the fake transport, clock and store, and assert on what it returns. A test that reaches into a Source kind's parsing internals or the store's layout is testing implementation; rewrite it through the seam.

## Source kinds

A new Source kind reads an official API or feed, keyed by the Source's own stable ID (ADR 0002). Scraping HTML is out of bounds.

## State and persistence

- Every `Watcher` operation that loads, changes and saves `WatcherState` runs inside `exclusively` (usually through `changeState`). Otherwise its awaits let another operation overwrite its save.
- A new SwiftData attribute is optional or has a default value, so an existing store still opens.
- Saved state that fails to decode makes the store's `load()` throw. Falling back to empty or default values is only for settings, where losing the value is harmless; Sources and Postings must never fall back, because the next save would overwrite them.
