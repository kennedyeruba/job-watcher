# 03: Location Filter with Home Region

**What to build:** Matches must now also pass the Location Filter. Settings offer three options, each with a one-line explanation under it: **Open to my region** (default: worldwide, a region containing the Home Region such as EMEA or Africa, or the Home Region's country or city), **Any remote**, and **Anywhere**; plus the Home Region (default Ghana / Accra / Africa / EMEA) and a **Count roles with no stated location** toggle (on by default). Each Posting carries a normalised list of locations; a Posting matches if any location qualifies. Under Open to my region, any location naming another country is rejected — region words match as whole terms so "South Africa" is never the region "Africa". A Posting with no locations or only plain "Remote" is No Stated Location and follows the toggle. Greenhouse location text is normalised here; later Source kinds add their structured fields.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Tests: "South Africa (Remote)", "Remote, Germany", "USA (Remote)" rejected under Open to my region
- [ ] Tests: "EMEA", "Remote - Africa", "Home based - Worldwide", "Remote, Global", "Accra, Ghana" accepted
- [ ] Tests: plain "Remote" and empty location follow the toggle; a multi-location Posting matches if any one qualifies
- [ ] Tests: Any remote and Anywhere behave as described; changing Home Region changes the outcome
- [ ] Owner checklist: settings show the three options with their explanations, the Home Region and the toggle; Canonical Matches change sensibly when switching options

Spec: `.scratch/job-watcher-v1/spec.md`
