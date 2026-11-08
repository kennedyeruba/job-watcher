# job-watcher

A personal Mac app that watches a chosen set of job boards and tells its owner when a new software engineering or developer role appears.

## Sources

**Source**:
One place being watched, such as a remote-jobs board or a single company's careers board.
_Avoid_: board, feed, link, site

**Source kind**:
The family a Source belongs to (a Greenhouse, Lever or Ashby company board, one of the supported remote-jobs boards, or Hacker News "Who is hiring"), which decides how its Postings are read.
_Avoid_: adapter, type, provider

## Postings

**Posting**:
One job listed on a Source, identified by that Source's own ID for it.
_Avoid_: job, listing, ad, opening

**Baseline**:
The Postings already on a Source when it is first added; they are recorded without notifying.
_Avoid_: initial import, backfill

**New Posting**:
A Posting whose ID job-watcher has not seen before on that Source; a repost under a new ID is new.
_Avoid_: fresh job, recent posting

## Matching

**Role Filter**:
The owner's single, editable test of whether a Posting's title is a software engineering or developer role, made of include and exclude keywords.
_Avoid_: keyword filter, search

**Location Filter**:
The owner's chosen rule for which work locations count, set in the app.
_Avoid_: region filter, remote filter

**Match**:
A Posting that passes both the Role Filter and the Location Filter.
_Avoid_: hit, result, alert

## Checking

**Check**:
One pass that reads every Source and finds New Postings and Matches.
_Avoid_: poll, sync, scan, refresh

**Failing Source**:
A Source whose recent Checks have not been able to read it.
_Avoid_: broken source, dead source
