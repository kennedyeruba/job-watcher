# 04: Editable filters re-applied to stored Postings

**What to build:** The owner can edit the Role Filter's include and exclude keyword lists in settings. Changing either filter (or the Location Filter options, Home Region or toggle from ticket 03) re-applies the filters to every stored Posting: Postings that start matching appear in the list as Read with no notification; Postings that stop matching leave the list. Hidden and Read state of Postings that keep matching is preserved.

**Blocked by:** 02, 03

**Status:** ready-for-agent

- [ ] Tests: adding an include keyword makes stored Postings match, as Read, with no notification
- [ ] Tests: adding an exclude keyword removes Matches; removing it brings them back with their earlier Read/Hidden state
- [ ] Tests: changing the Location Filter re-evaluates stored Postings without notifying
- [ ] Owner checklist: edit keywords in settings and see the list update immediately

Spec: `.scratch/job-watcher-v1/spec.md`
