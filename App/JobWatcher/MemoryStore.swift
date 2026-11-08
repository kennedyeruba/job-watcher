import WatcherCore

/// Keeps Watcher core's state for this launch only. Ticket 02 replaces it with SwiftData.
actor MemoryStore: WatcherStore {
    private var state = WatcherState()

    func load() -> WatcherState { state }

    func save(_ updated: WatcherState) {
        state = updated
    }
}
