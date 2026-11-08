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
