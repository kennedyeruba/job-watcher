# Native Swift/SwiftUI menu-bar app

job-watcher is a SwiftUI `MenuBarExtra` app (no Dock icon) rather than Electron, Tauri or a launchd script. Apple supplies every piece it needs (menu bar, notifications, launch at login, energy-aware scheduling), and on Apple silicon the automatic ad-hoc signature is enough for an app built and run on the owner's own Mac, whereas Electron's login items need signing and notarisation to work reliably. The cost is that the coding agent cannot run Xcode itself: Source-reading and matching logic lives in a Swift package so it can be tested with `swift test`, and the owner runs builds. See `docs/research/stack-and-job-sources.md`.

The owner's Mac runs macOS 26.7.1 with Xcode 27.2 and Swift 6.4.2 (checked 2026-11-08), so the app targets macOS 26 and can use SwiftData and Swift Testing without fallbacks.
