# 11: Launch at login and first run

**What to build:** job-watcher registers to launch at login by default via SMAppService (macOS asks the owner to approve), with a settings switch to turn it off that reflects the real registration status. On first run it asks for notification permission; if the owner declines, the app shows a clear in-app note explaining notifications are off and how to turn them on in System Settings.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Owner checklist: on first run, the login-item approval and notification prompt appear; after restart the app is running
- [ ] Owner checklist: turning launch at login off in settings removes it from Login Items
- [ ] Owner checklist: declining notifications shows the in-app note
- [ ] Any decision logic (e.g. whether to show the note) is tested through the seam

Spec: `.scratch/job-watcher-v1/spec.md`
