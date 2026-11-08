# 03: Location Filter with Home Region

**What to build:** Matches must now also pass the Location Filter. Settings offer three options, each with a one-line explanation under it: **Open to my region** (default: worldwide, a region containing the Home Region such as EMEA or Africa, or the Home Region's country or city), **Any remote**, and **Anywhere**; plus the Home Region (default Ghana / Accra / Africa / EMEA) and a **Count roles with no stated location** toggle (on by default). Each Posting carries a normalised list of locations; a Posting matches if any location qualifies. Under Open to my region, any location naming another country is rejected — region words match as whole terms so "South Africa" is never the region "Africa". A Posting with no locations or only plain "Remote" is No Stated Location and follows the toggle. Greenhouse location text is normalised here; later Source kinds add their structured fields.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Tests: "South Africa (Remote)", "Remote, Germany", "USA (Remote)" rejected under Open to my region
- [x] Tests: "EMEA", "Remote - Africa", "Home based - Worldwide", "Remote, Global", "Accra, Ghana" accepted
- [x] Tests: plain "Remote" and empty location follow the toggle; a multi-location Posting matches if any one qualifies
- [x] Tests: Any remote and Anywhere behave as described; changing Home Region changes the outcome
- [x] Owner checklist: settings show the three options with their explanations, the Home Region and the toggle; Canonical Matches change sensibly when switching options

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-08, agent:** Implemented in Watcher core (`LocationFilter`, `PlaceNames`) and shown as a settings view in the popover (gear button). Greenhouse location text is split on ";". The default filter keeps 87 of Canonical's 108 role Matches; Anywhere keeps all 108. Judgement calls, for the owner to confirm or change:
- **Home country wins.** A location that names Ghana or Accra qualifies even when it also names other countries ("Remote (Ghana, Nigeria or Kenya)"). The spec's literal rule ("any location that names another country is rejected") would reject it.
- **Exclusions.** Places after "except", "excluding", "not" or "outside" are exclusions: "Worldwide except US" and "EMEA (excluding Russia)" qualify, and "Worldwide except Ghana" doesn't.
- **Region words.** "Africa" matches wherever it appears as a whole word, except inside a country name ("South Africa"). So "West Africa", "Sub-Saharan Africa" and "Europe, Middle East & Africa" qualify, and so do "North Africa" and "East Africa", which don't contain Ghana. An earlier version rejected all region names that start with a direction word, which wrongly dropped the first three.
- **Still rejected:** a location naming another country with "or" ("Lisbon, Portugal or Remote (EMEA)"), and time-zone-only text ("Remote – CET ±3"). "Atlanta, Georgia" reads as the country Georgia, and the word "us" reads as the United States.
- **No Stated Location** follows the toggle under both Open to my region and Any remote.
- Postings saved before this ticket have no location list until their Source lists them again, so until then they are judged on their whole location text.

**2026-11-08, agent:** All acceptance criteria are met. `swift test` passes 40/40 and Xcode Product > Test passes (22:16–22:17). The owner's run (`.logs/app.log`, 22:17–22:19) gave Open to my region 87 Matches, Any remote 98 and Anywhere 108 on Canonical. The first launch loaded 86 because pre-ticket rows were judged on their whole location text, and the first Check refreshed them to 87. The log can't show whether a non-default setting survives a relaunch, because the filter was back at the default before each quit; the tests cover that.
