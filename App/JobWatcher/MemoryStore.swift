import WatcherCore

/// Keeps Watcher core's state for this launch only; the fallback when SwiftData can't open.
actor MemoryStore: WatcherStore {
    private var state = WatcherState()

    func load() -> WatcherState { state }

    func save(_ updated: WatcherState) {
        state = updated
    }
}
