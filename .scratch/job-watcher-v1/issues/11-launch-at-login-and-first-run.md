# 11: Launch at login and first run

**What to build:** job-watcher registers to launch at login by default via SMAppService (macOS asks the owner to approve), with a settings switch to turn it off that reflects the real registration status. On first run it asks for notification permission; if the owner declines, the app shows a clear in-app note explaining notifications are off and how to turn them on in System Settings.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Owner checklist: on first run, the login-item approval and notification prompt appear; after restart the app is running
- [ ] Owner checklist: turning launch at login off in settings removes it from Login Items
- [ ] Owner checklist: declining notifications shows the in-app note
- [x] Any decision logic (e.g. whether to show the note) is tested through the seam

Spec: `.scratch/job-watcher-v1/spec.md`

## Comments

**2026-11-09, agent:** Implemented; waiting on the owner's `swift test`, Xcode build and checklist run. Decisions:
- **Launch at login** is registered with `SMAppService.mainApp` once, on first run. Watcher core's `claimFirstRunLaunchAtLogin()` is true only the first time, so a store from before this ticket gets it on its next launch, and turning it off later stays off. Settings has a switch that shows the real status, read again each time the popover or settings open. While macOS waits for approval, it says so and offers an "Open Login Items" button.
- **Notifications:** permission is asked at launch, and macOS prompts only the first time. The permission is read again whenever the popover opens. When it's denied, `NotificationNote.forPermission` gives the note shown above the list, with an "Open Notification Settings" button.

**2026-11-09, agent:** `swift test` passes 139/139 and Xcode Product > Test passes (18:41). The owner's run so far (`.logs/app.log`, 18:41–18:44):
- The first launch with this build turned on launch at login, and its status read "on" straight away.
- The settings switch turned it off (18:43) and back on (18:44).
- Still to verify: the app running after a restart; turning it off removing it from Login Items, as seen in System Settings; and the note with notifications turned off. The log shows notifications as allowed at each popover open, so they weren't turned off.

**2026-11-09, agent:** After the restart, job-watcher launched by itself at 19:12, with no Xcode build since 18:41. It didn't set up launch at login again, as the first-run rule intends. Still to verify: the notifications-off note (the log shows notifications allowed at every popover open), and the entry leaving System Settings › Login Items when it's turned off.
