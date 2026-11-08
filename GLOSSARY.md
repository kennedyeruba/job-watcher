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
One job listed on a Source, identified by that Source's own ID for it. On Hacker News "Who is hiring", each top-level comment in the current month's thread is one Posting.
_Avoid_: job, listing, ad, opening

**Baseline**:
The Postings already on a Source when it is first added; they are recorded without notifying.
_Avoid_: initial import, backfill

**New Posting**:
A Posting whose ID job-watcher has not seen before on that Source; a repost under a new ID is new.
_Avoid_: fresh job, recent posting

**Closed Posting**:
A Posting that has disappeared from its Source since an earlier Check, usually because the role was filled or withdrawn.
_Avoid_: expired, deleted, removed

## Matching

**Role Filter**:
The owner's single, editable test of whether a Posting's title is a software engineering or developer role, made of include and exclude keywords.
_Avoid_: keyword filter, search

**Location Filter**:
The owner's chosen rule for which work locations count, set in the app.
_Avoid_: region filter, remote filter

**Home Region**:
The owner's own country, city and the wider regions containing them (for example Ghana, Accra, Africa, EMEA), against which the Location Filter judges a Posting.
_Avoid_: my location, country setting

**No Stated Location**:
A Posting that gives no country or region, including one listed only as "Remote".
_Avoid_: unknown location, location-less

**Match**:
A Posting that passes both the Role Filter and the Location Filter.
_Avoid_: hit, result, alert

**Unread / Read**:
Whether the owner has looked at a Match yet; separate from whether the Posting is new to job-watcher.
_Avoid_: new, seen, unseen (for this meaning)

**Hidden Match**:
A Match the owner has dismissed from the list.
_Avoid_: archived, deleted

## Checking

**Check**:
One pass that reads every Source and finds New Postings and Matches.
_Avoid_: poll, sync, scan, refresh

**Daily Check**:
The Check that runs once a day at the owner's chosen time, or at the next wake if the Mac was asleep then.
_Avoid_: scheduled poll, cron

**Check Now**:
A Check the owner starts by hand; it warns before reading any Source sooner than that Source allows.
_Avoid_: manual refresh, force sync

**Fetch Allowance**:
How often a Source permits being read, as stated by that Source.
_Avoid_: rate limit, cooldown, throttle

**Failing Source**:
A Source whose recent Checks have not been able to read it.
_Avoid_: broken source, dead source
